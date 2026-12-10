import { columnas } from './control_reporteria_gerencial.js';

export async function archivoReporte(r, formato) {
  const meta = [
    ['Reporte', r.tipo], ['Desde', r.desde], ['Hasta', r.hasta],
    ['Responsable', r.responsable], ['Generado', new Date(r.generadoMs).toISOString()],
  ];
  const datos = [columnas[r.tipo], ...r.filas];
  if (formato === 'csv') {
    const celda = v => {
      const seguro = typeof v === 'string' && /^\s*[=+@-]/.test(v) ? "'" + v : String(v);
      return '"' + seguro.replaceAll('"', '""') + '"';
    };
    const csv = [...meta, [], ...datos].map(f => f.map(celda).join(',')).join('\r\n');
    return new Blob(['\uFEFF', csv], {type:'text/csv;charset=utf-8'});
  }
  const {default: ExcelJS} = await import('exceljs');
  const libro = new ExcelJS.Workbook();
  libro.addWorksheet('Período').addRows(meta);
  const hoja = libro.addWorksheet('Reporte');
  hoja.addRows(datos);
  hoja.getRow(1).font = {bold:true};
  hoja.columns.forEach(col => { col.width = 25; });
  if (r.tipo === 'permanencia' || r.tipo === 'asistencia') hoja.getColumn(5).numFmt = '0.00';
  return new Blob([await libro.xlsx.writeBuffer()], {
    type:'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  });
}

export function descargar(blob, nombre) {
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = nombre;
  link.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
