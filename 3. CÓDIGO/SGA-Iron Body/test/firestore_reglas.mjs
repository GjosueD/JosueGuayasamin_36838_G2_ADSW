// Ejecutar con firebase emulators:exec y un proyecto demo-ironbody aislado.
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const host = process.env.FIRESTORE_EMULATOR_HOST;
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
for (const endpoint of [host, authHost]) {
  assert.match(endpoint ?? '', /^(127\.0\.0\.1|localhost):\d+$/);
}
const database = 'projects/demo-ironbody/databases/(default)/documents';
const base = `http://${host}/v1/${database}`;
const headers = token => ({Authorization: `Bearer ${token}`, 'Content-Type': 'application/json'});
const schema = JSON.parse(await readFile(new URL('../docs/firestore.json', import.meta.url)));
function encode(value) {
  if (value === null) return {nullValue: null};
  if (typeof value === 'number') return {integerValue: String(value)};
  if (typeof value === 'boolean') return {booleanValue: value};
  return {stringValue: value};
}
function write(path, data, stamp) {
  const fields = Object.fromEntries(Object.entries(data).map(([k,v]) => [k,encode(v)]));
  const result = {update: {name: `${database}/${path}`, fields}};
  if (stamp) result.updateTransforms = [{fieldPath: stamp, setToServerValue: 'REQUEST_TIME'}];
  return result;
}
async function commit(token, writes, expected = 200) {
  const res = await fetch(base + ':commit', {
    method: 'POST', headers: headers(token), body: JSON.stringify({writes}),
  });
  assert.equal(res.status, expected, await res.text());
}
async function cuenta() {
  const r = await fetch(`http://${authHost}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo`, {
    method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({returnSecureToken:true}),
  });
  const data = await r.json();
  assert.ok(data.idToken, JSON.stringify(data));
  return data;
}
const socio = await cuenta();
const uid = socio.localId;
const token = socio.idToken;
const otro = await cuenta();
const area = 'aforo_actual/area_musculacion';
const hora = '2026-12-09_08';
const decision = `consentimientos/${uid}`;
const periodo = `${decision}/periodos/concesion`;
await commit('owner', [write(area,schema[area]),write('configuracion/general',schema['configuracion/general'])]);
await commit(token,[write(decision,{estado:'Otorgado',decisionId:'concesion',fechaMs:1000}),
  write(periodo,{desdeMs:1000,hastaMs:null})]);
const sesion = {estado:'musculacion',entradaId:`${uid}:a`,entradaMs:1100,ultimaMs:1100,
  desdeConteoMs:1100,pausaMs:null,retornoMs:null,ultimoEventoId:`${uid}:a`};
const evento = {clienteId:uid,periodo:'concesion',tipo:'entrada',rssi:-65,fechaMs:1100,diferido:false,
  resultado:'aplicado',reservaInicioMs:null,reservaFinMs:null,relojDemoMs:null};
function conteo(cantidad) {
  return [write(area,{cantidad,franja:hora},'actualizadoEn'),
    write(`historial_franjas/${hora}`,{cantidad},'actualizadoEn')];
}
await commit(token,[write(`sesiones/${uid}`,sesion), ...conteo(1),
  write(`presencias/${uid}:a`,evento,'registradoEn')]);
assert.equal((await fetch(`${base}/sesiones/${uid}`,{headers:headers(otro.idToken)})).status,403);
assert.equal((await fetch(`${base}/${area}`,{headers:headers(otro.idToken)})).status,200);
await commit('owner',[write(`roles/${otro.localId}`,{rol:'recepcionista'})]);
assert.equal((await fetch(`${base}/sesiones/${uid}`,{headers:headers(otro.idToken)})).status,200);
await commit(token,[write(decision,{estado:'Revocado',decisionId:'revocacion',fechaMs:1300}),
  write(periodo,{desdeMs:1000,hastaMs:1300}),write(`sesiones/${uid}`,
  {...sesion,estado:'cerrada',desdeConteoMs:null,ultimaMs:1300,ultimoEventoId:null}),...conteo(0)]);
await commit(token,[write(`presencias/${uid}:b`,{...evento,fechaMs:1200,diferido:true,
  resultado:'historico'},'registradoEn')]);
const final = await (await fetch(`${base}/${area}`,{headers:headers(token)})).json();
assert.equal(final.fields.cantidad.integerValue,'0');
console.log('Reglas verificadas: consentimiento, sesión, conteo, franja, lectura por rol y auditoría diferida.');
