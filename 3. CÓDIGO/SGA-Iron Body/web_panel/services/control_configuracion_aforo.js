export const parametrosIniciales = {
  picoInicio: 18, picoFin: 19, franjasPico: '18:00-19:00', avisosDiarios: 2, intervaloAvisoHoras: 2,
  textoAviso: 'Alta afluencia en musculación.', vencimientoProximoDias: 30,
  inferenciaMin: 3, inferenciaMax: 4, salidaInferidaHoras: 3, version: 0, ultimaCalibracionMs: 0,
};

export function franjas(entrada) {
  const hora = '[01][0-9]|2[0-3]';
  const intervalo = new RegExp(`^((?:${hora}):[0-5][0-9])-((?:${hora}):[0-5][0-9]|24:00)$`);
  const minutos = cadena => {
    const [h, m] = cadena.split(':').map(Number);
    return h * 60 + m;
  };
  const valores = entrada.split(',').map(texto => {
    const tramo = intervalo.exec(texto.trim());
    if (!tramo) throw new Error('Escribe las franjas como 07:00-09:00,18:00-19:00.');
    return [minutos(tramo[1]), minutos(tramo[2])];
  }).sort((a, b) => a[0] - b[0]);
  if (valores.length > 6 || valores.some(([inicio, fin], i) =>
    inicio >= fin || i > 0 && valores[i - 1][1] > inicio)) {
    throw new Error('Usa hasta seis franjas de inicio anterior al fin y sin cruces.');
  }
  return valores;
}

export function validarParametros(p) {
  const dentro = (v, min, max, entero = false) =>
    Number.isFinite(v) && v >= min && v <= max && (!entero || Number.isInteger(v));
  if (!dentro(p.umbralModerado, 1, 99) || !dentro(p.umbralAlerta, p.umbralModerado, 99.99)) {
    throw new Error('Revisa los porcentajes. Moderado debe preceder a alta afluencia y Lleno comienza al 100 %.');
  }
  franjas(p.franjasPico);
  if (!dentro(p.graciaClaseMin, 5, 60, true) || !dentro(p.inferenciaMin, 2, 3) ||
      !dentro(p.inferenciaMax, 4, 6)) throw new Error('Gracia de 5 a 60 min. Rango de inferencia entre 2 y 6 h, incluyendo 3–4 h.');
  if (!dentro(p.avisosDiarios, 1, 24, true) || !dentro(p.intervaloAvisoHoras, 1, 24) ||
      !dentro(p.vencimientoProximoDias, 1, 365, true) || !p.textoAviso.trim() || p.textoAviso.length > 180) {
    throw new Error('Revisa los límites de avisos, su texto y los días de vencimiento próximo.');
  }
}

export function recalcularUmbral(visitas, config) {
  const muestras = visitas.filter(v => v.motivo === 'salida' && v.inicioConteoMs != null)
    .map(v => v.musculacionMs / 3600000).sort((a, b) => a - b);
  if (muestras.length < 30) return 4;
  const p95 = muestras[Math.ceil(muestras.length * 0.95) - 1];
  return Math.round(Math.min(config.inferenciaMax, Math.max(config.inferenciaMin, p95)) * 100) / 100;
}

export function simularAviso(config, porcentaje, anteriores, horas, evento) {
  if (evento === 'saturacion') return 'Musculación alcanzó su capacidad máxima.';
  if (evento === 'descongestion') return 'Musculación tiene espacio disponible.';
  if (porcentaje >= config.umbralAlerta && anteriores < config.avisosDiarios &&
      horas >= config.intervaloAvisoHoras) return config.textoAviso;
  return 'La política configurada no emitiría un aviso ordinario.';
}
