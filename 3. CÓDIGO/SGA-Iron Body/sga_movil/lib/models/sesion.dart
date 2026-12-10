import 'configuracion.dart';
import 'presencia.dart';

enum EstadoSesion { musculacion, clase, cerrada }

class Sesion {
  const Sesion(
    this.estado,
    this.entradaId,
    this.entradaMs,
    this.ultimaMs,
    this.desdeConteoMs,
    this.pausaMs,
    this.retornoMs,
  );
  final EstadoSesion estado;
  final String entradaId;
  final int entradaMs, ultimaMs;
  final int? desdeConteoMs, pausaMs, retornoMs;
  bool get cuenta => estado == EstadoSesion.musculacion;
  bool get abierta => estado != EstadoSesion.cerrada;

  factory Sesion.abrir(Presencia p, Configuracion c) {
    final inicio = p.reservaInicioMs, fin = p.reservaFinMs;
    final retorno = fin == null
        ? null
        : fin + c.graciaClaseMin * Duration.millisecondsPerMinute;
    final conReserva = inicio != null && retorno != null && p.fechaMs < retorno;
    final anticipada =
        conReserva && p.fechaMs < inicio - 20 * Duration.millisecondsPerMinute;
    final cuenta = !conReserva || anticipada;
    return Sesion(
      cuenta ? EstadoSesion.musculacion : EstadoSesion.clase,
      p.id,
      p.fechaMs,
      p.fechaMs,
      cuenta ? p.fechaMs : null,
      anticipada ? inicio - 5 * Duration.millisecondsPerMinute : null,
      conReserva ? retorno : null,
    );
  }

  Sesion cerrar(int ms) =>
      Sesion(EstadoSesion.cerrada, entradaId, entradaMs, ms, null, null, null);
  Sesion iniciarClase(int ms) => Sesion(
    EstadoSesion.clase,
    entradaId,
    entradaMs,
    ms,
    null,
    null,
    retornoMs,
  );
  Sesion terminarGracia(int ms) => Sesion(
    EstadoSesion.musculacion,
    entradaId,
    entradaMs,
    ms,
    ms,
    null,
    null,
  );
  ({TipoPresencia tipo, int fechaMs})? siguiente(Configuracion config) {
    if (!abierta) return null;
    if (!cuenta) return (tipo: TipoPresencia.finGracia, fechaMs: retornoMs!);
    final vence = desdeConteoMs! + config.inferenciaMs;
    if (pausaMs != null && pausaMs! <= vence) {
      return (tipo: TipoPresencia.inicioClase, fechaMs: pausaMs!);
    }
    return (tipo: TipoPresencia.inferida, fechaMs: vence);
  }

  Map<String, dynamic> toMap() => {
    'estado': estado.name,
    'entradaId': entradaId,
    'entradaMs': entradaMs,
    'ultimaMs': ultimaMs,
    'desdeConteoMs': desdeConteoMs,
    'pausaMs': pausaMs,
    'retornoMs': retornoMs,
  };
  factory Sesion.desde(Map<String, dynamic> m) => Sesion(
    EstadoSesion.values.byName(m['estado']),
    m['entradaId'],
    m['entradaMs'],
    m['ultimaMs'],
    m['desdeConteoMs'],
    m['pausaMs'],
    m['retornoMs'],
  );

  static Sesion? transicion(
    Presencia p,
    Sesion? s,
    Configuracion cfg,
    String? esperada,
    int? relojDemoMs,
  ) {
    if (s != null && p.fechaMs < s.ultimaMs) return null;
    if (p.tipo == TipoPresencia.entrada) {
      return s?.abierta == true ? null : Sesion.abrir(p, cfg);
    }
    if (s == null || !s.abierta) return null;
    if (p.tipo == TipoPresencia.salida) return s.cerrar(p.fechaMs);
    if (s.entradaId != esperada) return null;
    final proximo = s.siguiente(cfg);
    if (proximo == null ||
        proximo.tipo != p.tipo ||
        (relojDemoMs == null
            ? proximo.fechaMs != p.fechaMs
            : proximo.fechaMs > relojDemoMs)) {
      return null;
    }
    return switch (p.tipo) {
      TipoPresencia.inferida => s.cerrar(p.fechaMs),
      TipoPresencia.inicioClase => s.iniciarClase(p.fechaMs),
      TipoPresencia.finGracia => s.terminarGracia(p.fechaMs),
      _ => null,
    };
  }
}
