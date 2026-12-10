import { franjaGuayaquil } from '../models/aforo.js';
import { columnas } from '../services/control_reporteria_gerencial.js';

const $ = id => document.getElementById(id);
const campos = {
  umbralModerado: ['Moderado desde (%)', 1, 99],
  umbralAlerta: ['Alta afluencia desde (%)', 1, 99],
  franjasPico: ['Franjas pico diarias (HH:MM-HH:MM, separadas por coma)'],
  graciaClaseMin: ['Gracia posclase (min)', 5, 60],
  inferenciaMin: ['Rango de inferencia mínimo (h)', 2, 3, 0.1],
  inferenciaMax: ['Rango de inferencia máximo (h)', 4, 6, 0.1],
  avisosDiarios: ['Avisos ordinarios por día', 1, 24],
  intervaloAvisoHoras: ['Intervalo entre avisos (h)', 1, 24],
  vencimientoProximoDias: ['Vencimiento próximo (días)', 1, 365],
  textoAviso: ['Texto de alta afluencia'],
};
const fechaHora = ms => new Intl.DateTimeFormat('es-EC', {
  dateStyle:'short', timeStyle:'short', timeZone:'America/Guayaquil',
}).format(ms);

function nodo(tag, contenido) {
  const el = document.createElement(tag);
  if (contenido != null) el.textContent = contenido;
  return el;
}

export class VistaGerencia {
  iniciar(acciones) {
    const hoy = franjaGuayaquil(Date.now()).slice(0, 10);
    $('reporte-desde').value = $('reporte-hasta').value = hoy;
    for (const [campo, [label, min, max, step = 1]] of Object.entries(campos)) {
      const caja = nodo('label', label);
      caja.className = min == null ? 'col-md-6' : 'col-6 col-lg-3';
      const input = nodo('input');
      Object.assign(input, {id:campo, className:'form-control', required:true, type:min == null ? 'text' : 'number'});
      if (min == null) input.maxLength = 180;
      else Object.assign(input, {min, max, step});
      caja.append(input);
      $('campos-config').append(caja);
    }
    $('form-config').onsubmit = e => {
      e.preventDefault();
      const edicion = Object.fromEntries(Object.keys(campos).map(c => [c,
        $(c).type === 'number' ? $(c).valueAsNumber : $(c).value.trim()]));
      edicion.franjasPico = edicion.franjasPico.replaceAll(/\s/g, '');
      acciones.guardar(edicion, this.version, $('config-confirmar').checked ? $('config-motivo').value.trim() : '');
    };
    $('config-recalibrar').onclick = acciones.recalibrar;
    $('config-recargar').onclick = acciones.recargar;
    $('config-simular').onclick = acciones.simular;
    $('form-reportes').onsubmit = e => {
      e.preventDefault();
      acciones.generar($('tipo-reporte').value, $('reporte-desde').value, $('reporte-hasta').value);
    };
    $('reportes-guardados').onchange = e => {
      if (e.target.value) acciones.abrir(e.target.value);
    };
    $('exportar-csv').onclick = () => acciones.exportar('csv');
    $('exportar-xlsx').onclick = () => acciones.exportar('xlsx');
    $('reporte-anterior').onclick = () => this.renderizar(this.pagina - 1);
    $('reporte-siguiente').onclick = () => this.renderizar(this.pagina + 1);
  }

  acceso(activo) {
    $('actividad-gerencia').hidden = !activo;
    $('gerencia').hidden = !activo;
    $('reporte-resultado').hidden = true;
    this.reporte = null;
    this.version = null;
    this.historial([]);
    this.mensaje('reporte', '');
    this.mensaje('config', '');
  }

  configuracion(c, recargar = false) {
    $('config-resumen').textContent = `Capacidad física: ${c.capacidadMax} personas · Lleno: 100 % · Salida inferida: ${c.salidaInferidaHoras} h`;
    if (!recargar && this.version != null) return;
    this.version = c.version;
    for (const id of Object.keys(campos)) $(id).value = c[id];
    $('config-motivo').value = '';
    $('config-confirmar').checked = false;
  }

  mensaje(seccion, texto, error = false) {
    const salida = $(`${seccion}-estado`);
    salida.textContent = texto;
    salida.classList.toggle('error', error);
  }

  historial(reportes) {
    $('reportes-guardados').replaceChildren(new Option('Abrir un reporte', ''),
      ...reportes.map(r => new Option(`${columnas[r.tipo][2]} · ${r.tipo} · ${r.desde} a ${r.hasta} · ${fechaHora(r.generadoMs)}`, r.id)));
  }

  resultado(reporte) {
    this.reporte = reporte;
    $('reporte-resultado').hidden = false;
    this.renderizar(0);
  }

  renderizar(pagina) {
    const {tipo, filas, detalle} = this.reporte;
    const porPagina = 12;
    this.pagina = pagina;
    const muestra = filas.slice(pagina * porPagina, (pagina + 1) * porPagina);
    const encabezado = nodo('thead');
    encabezado.insertRow().append(...columnas[tipo].map(c => nodo('th', c)));
    const cuerpo = nodo('tbody');
    for (const fila of muestra) {
      const tr = cuerpo.insertRow();
      for (const valor of fila) tr.insertCell().textContent = valor;
    }
    $('reporte-tabla').replaceChildren(encabezado, cuerpo);
    const grafico = $('reporte-grafico');
    grafico.replaceChildren();
    const metricas = fila => tipo === 'auditoria'
      ? [['sincronizados', fila[2]], ['descartes', fila[3]]]
      : [[tipo === 'permanencia' ? 'h' : '%', fila[4]]];
    const limite = Math.max(1, ...muestra.flatMap(f => metricas(f).map(([, n]) => Number(n) || 0)));
    for (const f of muestra) {
      for (const [unidad, numero] of metricas(f)) {
        if (typeof numero !== 'number') continue;
        const fila = nodo('div');
        fila.className = 'fila-reporte';
        const titulo = tipo === 'auditoria' ? `${f[0]} ${f[1]} · ${unidad}` : f[1];
        const barra = nodo('progress');
        Object.assign(barra, {max:limite, value:numero, ariaLabel:`${titulo} · ${numero}`});
        fila.append(nodo('span', titulo), barra, nodo('span', tipo === 'auditoria' ? numero : `${numero} ${unidad}`));
        grafico.append(fila);
      }
    }
    $('reporte-detalle').hidden = tipo !== 'auditoria';
    const franjas = new Set(muestra.map(f => `${f[0]}_${f[1].slice(0, 2)}`));
    const eventos = detalle.filter(e => e.tipo === 'sincronizacion' && franjas.has(franjaGuayaquil(e.fechaMs)));
    $('reporte-horas').replaceChildren(...eventos
      .map(e => nodo('li', `Captura ${fechaHora(e.fechaMs)} · sincronización ${fechaHora(e.registradoEn.seconds * 1000)}`)));
    $('reporte-pagina').textContent = filas.length ? `${pagina * porPagina + 1}–${pagina * porPagina + muestra.length} de ${filas.length}` : 'Sin datos en el período';
    $('reporte-anterior').disabled = pagina === 0;
    $('reporte-siguiente').disabled = (pagina + 1) * porPagina >= filas.length;
  }
}
