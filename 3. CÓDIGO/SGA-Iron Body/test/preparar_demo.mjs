import { readFile } from 'node:fs/promises';

const auth = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const base = 'http://127.0.0.1:8080/v1/projects/demo-ironbody/databases/(default)/documents';
const datos = JSON.parse(await readFile(new URL('../docs/firestore.json', import.meta.url)));
const cuentas = JSON.parse(await readFile(new URL('../docs/cuentas.demo.json', import.meta.url)));
const admin = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

async function crearDocumento(path, data) {
  const [collection, id] = path.split('/');
  const fields = Object.fromEntries(Object.entries(data).map(([key,value]) => [
    key, value === null ? {nullValue:null} : typeof value === 'number'
      ? {integerValue:String(value)} : {stringValue:value}
  ]));
  const res = await fetch(`${base}/${collection}?documentId=${id}`, {
    method:'POST', headers:admin, body:JSON.stringify({fields})
  });
  if (!res.ok && res.status !== 409) throw new Error(await res.text());
}

async function autenticarDemo(email) {
  const body = JSON.stringify({email, password:'IronBodyDemo0', returnSecureToken:true});
  const peticion = {method:'POST', headers:{'Content-Type':'application/json'}, body};
  let res = await fetch(`${auth}/accounts:signUp?key=demo`, peticion);
  let data = await res.json();
  if (data.error?.message === 'EMAIL_EXISTS') {
    res = await fetch(`${auth}/accounts:signInWithPassword?key=demo`, peticion);
    data = await res.json();
  }
  if (!res.ok) throw new Error(JSON.stringify(data));
  return data.localId;
}

await crearDocumento('configuracion/general', datos['configuracion/general']);
await crearDocumento('aforo_actual/area_musculacion', datos['aforo_actual/area_musculacion']);
for (const cuenta of cuentas) {
  const uid = await autenticarDemo(cuenta.email);
  if (cuenta.rol !== 'socio') await crearDocumento(`roles/${uid}`, {rol:cuenta.rol});
}
console.log('Demo preparada con dos socios, recepción y gerencia.');
