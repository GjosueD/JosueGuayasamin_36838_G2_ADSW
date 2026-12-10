import { ControlReporteriaGerencial } from '../services/control_reporteria_gerencial.js';
import { parametrosIniciales, recalcularUmbral, simularAviso } from '../services/control_configuracion_aforo.js';
import { archivoReporte, descargar } from '../services/exportar_reporte.js';

export class PanelGerencia {
  constructor(repo, vista) {
    this.repo = repo;
    this.vista = vista;
    this.reportes = new ControlReporteriaGerencial(repo);
    this.ocupaciones = new Set();
  }

  iniciar() {
    this.vista.iniciar({
      generar: (tipo, desde, hasta) => this.operar('reporte', async usuario => {
        if (!this.config) throw new Error('Espera a que cargue la configuración.');
        const reporte = await this.reportes.generar(tipo, desde, hasta, this.config, usuario);
        const historial = await this.repo.reportesGuardados();
        return () => { this.vista.resultado(reporte); this.vista.historial(historial); };
      }),
      abrir: id => this.operar('reporte', async () => {
        const reporte = await this.repo.abrirReporte(id);
        return () => this.vista.resultado(reporte);
      }),
      exportar: formato => this.operar('reporte', async () => {
        const r = this.vista.reporte;
        if (!r) return;
        const inicio = performance.now();
        const blob = await archivoReporte(r, formato);
        return () => {
          descargar(blob, `ironbody-${r.tipo}-${r.desde}.${formato}`);
          this.vista.mensaje('reporte', `Exportación preparada en ${((performance.now() - inicio) / 1000).toFixed(2)} s.`);
        };
      }),
      guardar: (edicion, version, motivo) => this.operar('config', async usuario => {
        const cambio = await this.repo.guardarConfiguracion(edicion, version, usuario, {motivo});
        return () => {
          if (cambio) {
            this.vista.version = null;
            if (this.config.version > version) this.vista.configuracion(this.config, true);
          }
          this.vista.mensaje('config', cambio ? 'Parámetros guardados y auditados.' : 'Los valores ya estaban guardados.');
        };
      }),
      recargar: () => this.config && this.vista.configuracion(this.config, true),
      recalibrar: () => this.recalibrar(false),
      simular: () => {
        if (this.config) this.vista.mensaje('config',
          simularAviso(this.config, this.config.umbralAlerta, 0, 24, 'ordinario'));
      },
    });
  }

  acceso(usuario) {
    this.usuario = usuario;
    this.config = null;
    this.ocupaciones.clear();
    this.vista.acceso(Boolean(usuario));
    if (usuario) this.operar('reporte', async () => {
      const historial = await this.repo.reportesGuardados();
      return () => this.vista.historial(historial);
    });
  }

  actualizar(raw) {
    if (!this.usuario || !raw) return;
    this.config = {...parametrosIniciales, ...raw};
    this.vista.configuracion(this.config);
  }

  recalibrar(automatica) {
    return this.operar('config', async usuario => {
      const c = this.config;
      const ahora = Date.now();
      if (automatica && ahora - c.ultimaCalibracionMs < 7 * 86400000) return;
      const visitas = await this.repo.rango('visitas', 'cierreMs', ahora - 28 * 86400000, ahora + 1);
      const umbral = recalcularUmbral(visitas, c);
      await this.repo.guardarConfiguracion({salidaInferidaHoras:umbral, ultimaCalibracionMs:ahora},
        c.version, usuario, {motivo:automatica ? 'Ciclo semanal' : 'Solicitud de Gerencia', tipo:'recalibracion'});
      return () => this.vista.mensaje('config', `Recalibración registrada. Umbral vigente de ${umbral} h.`);
    });
  }

  async operar(seccion, accion) {
    const usuario = this.usuario;
    if (!usuario || !this.config && seccion === 'config' || this.ocupaciones.has(seccion)) return;
    this.ocupaciones.add(seccion);
    this.vista.mensaje(seccion, 'Procesando…');
    try {
      const aplicar = await accion(usuario);
      if (this.usuario === usuario) {
        this.vista.mensaje(seccion, '');
        aplicar?.();
      }
    } catch (e) {
      if (this.usuario === usuario) this.vista.mensaje(seccion, e.message, true);
    } finally {
      if (this.usuario === usuario) this.ocupaciones.delete(seccion);
    }
  }
}
