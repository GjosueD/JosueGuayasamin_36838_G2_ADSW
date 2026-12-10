import assert from 'node:assert/strict';
import { initializeApp, deleteApp } from 'firebase/app';
import { connectAuthEmulator, getAuth, signInWithEmailAndPassword } from 'firebase/auth';
import { connectFirestoreEmulator, doc, getDoc, getFirestore, runTransaction, serverTimestamp } from 'firebase/firestore';
import { RepositorioSGA } from '../repositories/repositorio_sga.js';
import { ControlReporteriaGerencial } from '../services/control_reporteria_gerencial.js';
import { parametrosIniciales, recalcularUmbral } from '../services/control_configuracion_aforo.js';
import { archivoReporte } from '../services/exportar_reporte.js';
import { franjaGuayaquil } from '../models/aforo.js';
import ExcelJS from 'exceljs';

const proyecto = {apiKey:'demo-api-key', projectId:'demo-ironbody'};
const apps = [];
async function acceso(nombre) {
  const app = initializeApp(proyecto, nombre);
  apps.push(app);
  const auth = getAuth(app);
  const db = getFirestore(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', {disableWarnings:true});
  connectFirestoreEmulator(db, '127.0.0.1', 8080);
  const {user} = await signInWithEmailAndPassword(auth, `${nombre}@ironbody.test`, 'IronBodyDemo0');
  return {user, db, repo:new RepositorioSGA(db)};
}

async function activar({user, db}) {
  const m = (await getDoc(doc(db, 'membresias_lectura', user.email))).data();
  const ref = doc(db, 'clientes', user.uid);
  await runTransaction(db, async tx => {
    if ((await tx.get(ref)).exists()) return;
    tx.set(ref, {correo:user.email, nombre:m.nombre, activadoEn:serverTimestamp()});
  });
}

try {
  const [gerencia, recepcion, general, suspendido] = await Promise.all(
    ['gerencia','recepcion','general','suspendido'].map(acceso));
  const configRef = doc(gerencia.db, 'configuracion/general');
  assert.equal(await gerencia.repo.rol(gerencia.user.uid), 'gerente');
  assert.equal(await recepcion.repo.rol(recepcion.user.uid), 'recepcionista');
  await activar(general);
  await assert.rejects(activar(suspendido), {code:'permission-denied'});
  await assert.rejects(getDoc(doc(suspendido.db, 'aforo_actual/area_musculacion')), {code:'permission-denied'});
  assert.ok((await getDoc(doc(general.db, 'aforo_actual/area_musculacion'))).exists());
  const config = {...parametrosIniciales, ...(await getDoc(configRef)).data()};
  await assert.rejects(recepcion.repo.guardarConfiguracion({umbralModerado:70},
    config.version, recepcion.user), {code:'permission-denied'});
  await assert.rejects(gerencia.repo.guardarConfiguracion({graciaClaseMin:61},
    config.version, gerencia.user), /Gracia/);
  await gerencia.repo.guardarConfiguracion({umbralModerado:70, inferenciaMax:5},
    config.version, gerencia.user, {motivo:'Ensayo Sprint 1'});
  await assert.rejects(gerencia.repo.guardarConfiguracion({umbralModerado:73},
    config.version, gerencia.user), /cambiaron/);
  const actualizado = (await getDoc(configRef)).data();
  assert.equal(actualizado.umbralModerado, 70);
  const ahora = Date.now();
  const dia = 86400000;
  const desde = franjaGuayaquil(ahora - 364 * dia).slice(0, 10);
  const hasta = franjaGuayaquil(ahora).slice(0, 10);
  const visitas = await gerencia.repo.rango('visitas','cierreMs', ahora - 28 * dia, ahora + 1);
  const umbral = recalcularUmbral(visitas, actualizado);
  await gerencia.repo.guardarConfiguracion({salidaInferidaHoras:umbral, ultimaCalibracionMs:ahora},
    actualizado.version, gerencia.user, {tipo:'recalibracion', motivo:'Prueba'});
  const servicio = new ControlReporteriaGerencial(gerencia.repo);
  for (const tipo of ['permanencia','asistencia','auditoria']) {
    const reporte = await servicio.generar(tipo, desde, hasta, actualizado, gerencia.user);
    assert.ok(reporte.filas.length > 0);
    for (const formato of ['csv','xlsx']) {
      const inicio = performance.now();
      const archivo = await archivoReporte(reporte, formato);
      console.log(`${tipo} · ${formato} · ${reporte.filas.length} filas · ${Math.round(performance.now() - inicio)} ms`);
      assert.ok(performance.now() - inicio < 60000);
      if (formato === 'xlsx') {
        const libro = new ExcelJS.Workbook();
        await libro.xlsx.load(await archivo.arrayBuffer());
        assert.equal(libro.getWorksheet('Reporte').rowCount, reporte.filas.length + 1);
        assert.deepEqual(libro.getWorksheet('Reporte').getRow(2).values.slice(1), reporte.filas[0]);
      }
    }
  }
  const historial = await gerencia.repo.reportesGuardados();
  assert.equal(historial.length, 3);
  const recuperado = await gerencia.repo.abrirReporte(historial[0].id);
  assert.ok(recuperado.filas.length > 0);
  await assert.rejects(recepcion.repo.abrirReporte(historial[0].id), {code:'permission-denied'});
  await assert.rejects(recepcion.repo.sociosParaReportes(), {code:'permission-denied'});
  console.log('Integración Sprint 1 verificada en Auth y Firestore Emulator.');
} finally {
  await Promise.all(apps.map(deleteApp));
}
