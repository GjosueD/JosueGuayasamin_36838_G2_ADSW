import test from 'node:test';
import assert from 'node:assert/strict';
import { asistencia, permanencia } from '../services/control_reporteria_gerencial.js';
import { franjas, parametrosIniciales, recalcularUmbral, simularAviso } from '../services/control_configuracion_aforo.js';

test('Permanencia considera dos cierres explícitos y excluye clase e inferencia', () => {
  const inicio = Date.parse('2026-12-09T10:00:00-05:00');
  const sesion = (clienteId, minutos, motivo, inicioConteoMs = inicio) => ({
    clienteId, inicioConteoMs, cierreMs:inicio + minutos * 60000, musculacionMs:minutos * 60000, motivo,
  });
  const reporte = permanencia([
    sesion('ana', 30, 'salida'), sesion('ana', 60, 'salida'), sesion('ana', 180, 'inferida'),
    sesion('eva', 180, 'inferida'), sesion('luis', 0, 'salida', null),
  ], new Map([['ana','Ana']]));
  assert.deepEqual(reporte.map(f => [f[0], f[4], f[5]]), [
    ['ana', 0.75, 2], ['eva', 'Sin dato confiable de permanencia', 0],
  ]);
});

test('Asistencia cruza dos franjas y usa membresías actualizadas', () => {
  const ahora = Date.parse('2026-12-09T21:00:00-05:00');
  const fechas = ['08:00','08:30','18:30','19:00'].map(h => Date.parse(`2026-12-09T${h}:00-05:00`));
  const visitas = fechas.map(entradaMs => ({clienteId:'ana', entradaMs}));
  const membresia = {nombre:'Ana', actualizadoMs:ahora - 1000, estado:'Desertor', vencimientoMs:ahora - 100000};
  const config = {...parametrosIniciales, franjasPico:'08:00-09:00,18:00-19:00'};
  assert.equal(asistencia(visitas,new Map([['ana',membresia]]),config,ahora)[0][4],75);
  assert.deepEqual(asistencia(visitas,new Map([['ana',{...membresia,actualizadoMs:ahora - 86400001}]]),config,ahora),[]);
  assert.throws(() => franjas('08:00-09:00,08:30-09:30'), /cruces/);
});

test('La recalibración exige 30 cierres y los avisos respetan el límite ordinario', () => {
  const visitas = Array.from({length:30}, () => ({motivo:'salida',inicioConteoMs:1,musculacionMs:2 * 3600000}));
  assert.equal(recalcularUmbral(visitas.slice(1),parametrosIniciales),4);
  assert.equal(recalcularUmbral(visitas,parametrosIniciales),3);
  const c = {...parametrosIniciales, umbralAlerta:80};
  assert.equal(simularAviso(c,80,1,2,'ordinario'), c.textoAviso);
  assert.match(simularAviso(c,80,2,2,'ordinario'), /no emitiría/);
  assert.match(simularAviso(c,100,10,0,'saturacion'), /capacidad máxima/);
});
