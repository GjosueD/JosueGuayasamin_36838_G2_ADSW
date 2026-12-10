export function calcularAforo(cantidad, config) {
  const porcentaje = cantidad * 100 / config.capacidadMax;
  const estado = porcentaje >= config.umbralLleno ? 'Lleno'
    : porcentaje >= config.umbralModerado ? 'Moderado' : 'Libre';
  return {cantidad, capacidad:config.capacidadMax, porcentaje, estado};
}

export function franjaGuayaquil(instante) {
  const iso = new Date(instante - 5 * 3600000).toISOString();
  return iso.slice(0, 10) + '_' + iso.slice(11, 13);
}

export function horaLocal(instante) {
  return new Intl.DateTimeFormat('es-EC', {
    timeZone:'America/Guayaquil', hour:'2-digit', minute:'2-digit', hourCycle:'h23'
  }).format(instante);
}
