import {initializeApp, deleteApp} from 'firebase/app';
import {connectAuthEmulator, getAuth, signInWithEmailAndPassword} from 'firebase/auth';
import {connectFirestoreEmulator, doc, getDoc, getFirestore} from 'firebase/firestore';
import {RepositorioSGA} from '../repositories/repositorio_sga.js';
import {parametrosIniciales, recalcularUmbral} from '../services/control_configuracion_aforo.js';

const dia = 86400000;
const ruta = 'projects/demo-ironbody/databases/(default)/documents';
const base = `http://127.0.0.1:8080/v1/${ruta}`;
const headers = {Authorization:'Bearer owner', 'Content-Type':'application/json'};
const app = initializeApp({apiKey:'demo-api-key', projectId:'demo-ironbody'});
const auth = getAuth(app);
const db = getFirestore(app);
connectAuthEmulator(auth, 'http://127.0.0.1:9099', {disableWarnings:true});
connectFirestoreEmulator(db, '127.0.0.1', 8080);
const repo = new RepositorioSGA(db);

async function peticion(url, body) {
  const r = await fetch(url, {method:'POST', headers, body:JSON.stringify(body)});
  if (!r.ok) throw new Error(await r.text());
  return r.json();
}

async function retirarSenales(ahora) {
  for (;;) {
    const respuesta = await peticion(base + ':runQuery', {structuredQuery:{
      from:[{collectionId:'presencias'}],
      where:{fieldFilter:{field:{fieldPath:'registradoEn'}, op:'LESS_THAN_OR_EQUAL',
        value:{timestampValue:new Date(ahora - dia + 15 * 60000).toISOString()}}},
      limit:200,
    }});
    const candidatos = respuesta.flatMap(r => r.document ? [r.document] : []);
    if (!candidatos.length) return;
    await peticion(base + ':commit', {writes:candidatos.map(d => ({
      // El recibo impide que un reintento vuelva a aplicar una presencia.
      update:{name:d.name, fields:{resultado:d.fields.resultado}},
      currentDocument:{updateTime:d.updateTime},
    }))});
    console.log(`Se retiraron ${candidatos.length} señales de proximidad local.`);
  }
}

async function ejecutar() {
  const ahora = Date.now();
  await retirarSenales(ahora);
  const config = {...parametrosIniciales, ...(await getDoc(doc(db, 'configuracion/general'))).data()};
  if (ahora - config.ultimaCalibracionMs < 7 * dia) return;
  const visitas = await repo.rango('visitas', 'cierreMs', ahora - 28 * dia, ahora + 1);
  const salidaInferidaHoras = recalcularUmbral(visitas, config);
  await repo.guardarConfiguracion({salidaInferidaHoras, ultimaCalibracionMs:ahora}, config.version,
    auth.currentUser, {motivo:'Ciclo semanal', tipo:'recalibracion'});
  console.log(`Umbral calibrado a ${salidaInferidaHoras} h.`);
}

try {
  await signInWithEmailAndPassword(auth, 'gerencia@ironbody.test', 'IronBodyDemo0');
  const continua = process.argv.includes('--watch');
  do {
    try {
      await ejecutar();
    } catch (error) {
      if (!continua) throw error;
      console.error(error.message);
    }
    if (continua) await new Promise(resolver => setTimeout(resolver, 15 * 60000));
  } while (continua);
} finally {
  await deleteApp(app);
}
