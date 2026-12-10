import assert from 'node:assert/strict';
import test from 'node:test';
import { calcularAforo, franjaGuayaquil } from '../models/aforo.js';
import { evaluarTransicion } from '../services/control_presencia.js';

const config = {capacidadMax:180, umbralModerado:60, umbralLleno:100, salidaInferidaHoras:3};
const entrada = 1796821200000;
const sesion = {estado:'musculacion', entradaMs:entrada, desdeConteoMs:entrada,
  pausaMs:null, retornoMs:null, ultimaMs:entrada, entradaId:'uid:entrada'};
const vence = entrada + 3 * 3600000;

test('Semáforo usa umbrales sin redondear', () => {
  assert.equal(calcularAforo(107,config).estado,'Libre');
  assert.equal(calcularAforo(108,config).estado,'Moderado');
  assert.equal(Math.round(calcularAforo(120,config).porcentaje),67);
  assert.equal(calcularAforo(180,config).estado,'Lleno');
  assert.equal(franjaGuayaquil(Date.parse('2026-12-09T04:00:00Z')),'2026-12-08_23');
});

test('La reconciliación usa el inicio de conteo y el plazo configurado', () => {
  assert.equal(evaluarTransicion(sesion,config,vence-1),null);
  const salida = evaluarTransicion(sesion,config,vence);
  assert.equal(salida.tipo,'inferida');
  assert.equal(salida.delta,-1);
  assert.equal(salida.siguiente.estado,'cerrada');
  const demo = evaluarTransicion(sesion,config,entrada+1,true);
  assert.equal(demo.fechaMs,entrada+1);
  assert.equal(demo.relojDemoMs,vence+1);
});

test('Al terminar la gracia comienza un nuevo período de conteo', () => {
  const retornoMs = entrada + 90 * 60000;
  const clase = {...sesion, estado:'clase', retornoMs, desdeConteoMs:null};
  assert.equal(evaluarTransicion(clase,config,retornoMs-1),null);
  const vuelta = evaluarTransicion(clase,config,retornoMs);
  assert.equal(vuelta.tipo,'finGracia');
  assert.equal(vuelta.delta,1);
  assert.equal(vuelta.siguiente.desdeConteoMs,retornoMs);
});
