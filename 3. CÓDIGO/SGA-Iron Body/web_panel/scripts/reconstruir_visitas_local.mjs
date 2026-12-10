// Solo para importar historial legado del emulador antes de retirar las señales.
const base = 'http://127.0.0.1:8080/v1/projects/demo-ironbody/databases/(default)/documents';
const headers = {Authorization:'Bearer owner', 'Content-Type':'application/json'};
const entero = n => ({integerValue:String(n)});
const texto = s => ({stringValue:s});
const nulo = {nullValue:null};
const respuesta = await fetch(base + ':runQuery', {
  method:'POST', headers,
  body:JSON.stringify({structuredQuery:{
    from:[{collectionId:'presencias'}], orderBy:[{field:{fieldPath:'registradoEn'},direction:'ASCENDING'}],
  }}),
});
if (!respuesta.ok) throw new Error(await respuesta.text());

const activas = new Map();
let importadas = 0;
async function crear(coleccion, id, fields) {
  const res = await fetch(`${base}/${coleccion}?documentId=${encodeURIComponent(id)}`,
    {method:'POST', headers, body:JSON.stringify({fields})});
  if (res.status === 409) return false;
  if (!res.ok) throw new Error(await res.text());
  return true;
}

for (const {documento, id} of (await respuesta.json()).flatMap(r =>
  r.document ? [{documento:r.document.fields,id:r.document.name.split('/').at(-1)}] : [])) {
  const uid = documento.clienteId.stringValue;
  const fecha = Number(documento.fechaMs.integerValue);
  const tipo = documento.tipo.stringValue;
  if (documento.diferido.booleanValue) {
    await crear('auditoria_sga', id, {tipo:texto('sincronizacion'), clienteId:texto(uid),
      fechaMs:entero(fecha), registradoEn:documento.registradoEn});
    continue;
  }
  if (documento.resultado.stringValue !== 'aplicado') continue;
  const periodo = documento.periodo.stringValue;
  if (tipo === 'entrada') {
    const inicio = documento.reservaInicioMs?.integerValue;
    const cuenta = inicio == null || fecha < Number(inicio) - 20 * 60000;
    activas.set(uid, {id, periodo, entrada:fecha, inicio:cuenta ? fecha : null,
      desde:cuenta ? fecha : null, acumulado:0});
    continue;
  }
  const visita = activas.get(uid);
  if (!visita || visita.periodo !== periodo || fecha < visita.entrada) continue;
  if (tipo === 'finGracia') {
    visita.inicio ??= fecha;
    visita.desde = fecha;
  } else if (tipo === 'inicioClase') {
    if (visita.desde != null) visita.acumulado += Math.max(0, fecha - visita.desde);
    visita.desde = null;
  } else if (tipo === 'salida' || tipo === 'inferida') {
    if (visita.desde != null) visita.acumulado += Math.max(0, fecha - visita.desde);
    const creado = await crear('visitas', visita.id, {
      clienteId:texto(uid), entradaMs:entero(visita.entrada),
      inicioConteoMs:visita.inicio == null ? nulo : entero(visita.inicio),
      musculacionMs:entero(visita.acumulado), cierreMs:entero(fecha), motivo:texto(tipo),
    });
    if (creado) importadas++;
    activas.delete(uid);
  }
}
console.log(`Visitas cerradas nuevas reconstruidas: ${importadas}.`);
