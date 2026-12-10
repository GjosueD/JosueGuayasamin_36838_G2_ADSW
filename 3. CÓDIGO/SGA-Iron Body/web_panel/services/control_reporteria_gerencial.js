import { franjaGuayaquil } from '../models/aforo.js';
import { franjas } from './control_configuracion_aforo.js';

const dia = ms => franjaGuayaquil(ms).slice(0, 10);
const dosDecimales = valor => Math.round(valor * 100) / 100;
export const columnas = {
  permanencia: ['Identificador de cliente', 'Nombre del cliente', 'Fecha', 'Franja horaria',
    'Tiempo de permanencia (h)', 'Cantidad de sesiones consideradas'],
  asistencia: ['Identificador de cliente', 'Nombre del cliente', 'Estado de membresía',
    'Fecha de vencimiento', 'Asistencia en horas pico (%)', 'Última asistencia'],
  auditoria: ['Fecha', 'Franja horaria', 'Eventos sincronizados', 'Descartes de buffer', 'Cambios administrativos'],
};

export function intervalo(desde, hasta) {
  const inicio = Date.parse(`${desde}T00:00:00-05:00`);
  const fin = Date.parse(`${hasta}T00:00:00-05:00`);
  if (!Number.isFinite(inicio + fin) || inicio > fin) throw new Error('Elige un rango válido.');
  return [inicio, fin + 86400000];
}

export function permanencia(visitas, nombres) {
  const grupos = new Map();
  const inferidas = new Map();
  const elegibles = new Set();
  for (const v of visitas) {
    if (v.inicioConteoMs == null) continue;
    const { clienteId: id } = v;
    const fecha = dia(v.cierreMs);
    const hora = franjaGuayaquil(v.inicioConteoMs).slice(-2) + ':00';
    const clave = `${id}|${fecha}`;
    if (v.motivo === 'inferida') {
      inferidas.set(clave, [id, nombres.get(id) ?? id, fecha, hora, 'Sin dato confiable de permanencia', 0]);
      continue;
    }
    if (v.motivo !== 'salida') continue;
    elegibles.add(id);
    const g = grupos.get(clave) ?? { id, fecha, hora, tiempo: 0, cantidad: 0 };
    if (g.hora !== hora) g.hora = 'Varias';
    g.tiempo += v.musculacionMs;
    g.cantidad++;
    grupos.set(clave, g);
  }
  return [
    ...[...grupos.values()].map(g => [g.id, nombres.get(g.id) ?? g.id, g.fecha, g.hora,
      dosDecimales(g.tiempo / g.cantidad / 3600000), g.cantidad]),
    ...[...inferidas.values()].filter(([id]) => !elegibles.has(id)),
  ];
}

export function asistencia(visitas, socios, config, ahora = Date.now()) {
  const grupos = new Map();
  const picos = franjas(config.franjasPico);
  for (const v of visitas) {
    const hora = Number(franjaGuayaquil(v.entradaMs).slice(-2)) * 60 + new Date(v.entradaMs).getUTCMinutes();
    const g = grupos.get(v.clienteId) ?? { total: 0, pico: 0, ultima: 0 };
    g.total++;
    if (picos.some(([inicio, fin]) => hora >= inicio && hora < fin)) g.pico++;
    g.ultima = Math.max(g.ultima, v.entradaMs);
    grupos.set(v.clienteId, g);
  }
  return [...grupos].flatMap(([id, g]) => {
    const m = socios.get(id);
    if (!m || ahora - m.actualizadoMs > 86400000 || m.actualizadoMs > ahora) return [];
    const proxima = m.vencimientoMs >= ahora &&
      m.vencimientoMs <= ahora + config.vencimientoProximoDias * 86400000;
    if (m.estado !== 'Desertor' && !proxima) return [];
    return [[id, m.nombre, m.estado, dia(m.vencimientoMs), dosDecimales(g.pico * 100 / g.total), dia(g.ultima)]];
  });
}

export function auditoria(eventos) {
  const grupos = new Map();
  for (const e of eventos) {
    const franja = franjaGuayaquil(e.fechaMs);
    const [fecha, hora] = franja.split('_');
    const fila = grupos.get(franja) ?? [fecha, hora + ':00', 0, 0, ''];
    if (e.tipo === 'sincronizacion') fila[2]++;
    else if (e.tipo === 'descarte') fila[3]++;
    else {
      const detalle = e.cambios?.map(c => `${c.campo}: ${c.anterior} → ${c.valor}`).join(', ');
      const texto = [e.tipo, detalle, e.motivo].filter(Boolean).join(' · ');
      fila[4] = [fila[4], texto].filter(Boolean).join(' | ');
    }
    grupos.set(franja, fila);
  }
  return [...grupos.values()];
}

export class ControlReporteriaGerencial {
  constructor(repo) { this.repo = repo; }

  async generar(tipo, desde, hasta, config, usuario) {
    const rango = intervalo(desde, hasta);
    let filas;
    let detalle = [];
    if (tipo === 'auditoria') {
      detalle = await this.repo.rango('auditoria_sga', 'fechaMs', ...rango);
      filas = auditoria(detalle);
    } else {
      const [visitas, socios] = await Promise.all([
        this.repo.rango('visitas', tipo === 'permanencia' ? 'cierreMs' : 'entradaMs', ...rango),
        this.repo.sociosParaReportes(),
      ]);
      filas = tipo === 'permanencia' ? permanencia(visitas,
        new Map([...socios].map(([id, m]) => [id, m.nombre]))) : asistencia(visitas, socios, config);
    }
    const reporte = { tipo, desde, hasta, filas, detalle, generadoMs: Date.now(),
      actorId: usuario.uid, responsable: usuario.email };
    await this.repo.guardarReporte(reporte);
    return reporte;
  }
}
