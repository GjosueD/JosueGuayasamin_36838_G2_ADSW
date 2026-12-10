export function siguienteTransicion(sesion, config) {
  if (sesion.estado === 'clase') {
    return {tipo:'finGracia', fechaMs:sesion.retornoMs};
  }
  if (sesion.estado !== 'musculacion') return null;
  const vence = sesion.desdeConteoMs + Math.round(config.salidaInferidaHoras * 3600000);
  if (sesion.pausaMs !== null && sesion.pausaMs <= vence) {
    return {tipo:'inicioClase', fechaMs:sesion.pausaMs};
  }
  return {tipo:'inferida', fechaMs:vence};
}

export function evaluarTransicion(sesion, config, ahora, demo = false) {
  const paso = siguienteTransicion(sesion, config);
  if (!paso || (demo && paso.tipo !== 'inferida')) return null;
  const relojDemoMs = demo ? paso.fechaMs + 1 : null;
  const fechaMs = demo ? ahora : paso.fechaMs;
  if (paso.fechaMs > (relojDemoMs ?? ahora) || fechaMs < sesion.ultimaMs) return null;

  const estado = {inferida:'cerrada', inicioClase:'clase', finGracia:'musculacion'}[paso.tipo];
  return {
    tipo:paso.tipo, fechaMs, relojDemoMs,
    delta:Number(estado === 'musculacion') - Number(sesion.estado === 'musculacion'),
    siguiente:{
      ...sesion, estado, ultimaMs:fechaMs, pausaMs:null,
      desdeConteoMs:estado === 'musculacion' ? fechaMs : null,
      retornoMs:estado === 'clase' ? sesion.retornoMs : null,
    },
  };
}

export class ControlPresenciaBLE {
  constructor(repo) { this.repo = repo; }

  async reconciliar(sesiones) {
    let aplicadas = 0;
    for (const {uid, entradaId} of sesiones) {
      // Una visita puede cambiar de clase a musculación y luego vencer.
      for (let paso = 0; paso < 3; paso++) {
        const tipo = await this.repo.transicion(uid, entradaId);
        if (!tipo) break;
        aplicadas++;
        if (tipo === 'inferida') break;
      }
    }
    return aplicadas;
  }
}
