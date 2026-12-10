import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../adapters/fuentes.dart';
import '../models/configuracion.dart';
import '../models/consentimiento.dart';
import '../models/presencia.dart';
import '../models/sesion.dart';
import '../repositories/buffer_offline.dart';
import '../repositories/repositorio_sga.dart';
import 'control_consentimiento_lopdp.dart';

class ControlPresenciaBLE {
  ControlPresenciaBLE(
    this.repo,
    this.buffer,
    this.consentimiento,
    this.beacons,
    this.membresias,
  );
  final RepositorioSGA repo;
  final BufferOffline buffer;
  final ControlConsentimientoLOPDP consentimiento;
  final FuenteBeaconBLE beacons;
  final FuenteMembresias membresias;
  final _resultados = StreamController<String>.broadcast();
  Stream<String> get resultados => _resultados.stream;
  final _subs = <StreamSubscription<dynamic>>[];
  StreamSubscription<LecturaBeacon>? _escaneo;
  Timer? _vencimiento, _reintento;
  Sesion? _sesion;
  Configuracion? _config;
  bool _demoOffline = false, _sinRed = false, _cerrado = false;
  bool get offline => _demoOffline || _sinRed;
  Future<void> _turno = Future.value();

  Future<T> _serial<T>(Future<T> Function() trabajo) {
    final f = _turno.then((_) => trabajo());
    _turno = f.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return f;
  }

  void _error(Object e, StackTrace st) {
    if (!_cerrado) _resultados.addError(e, st);
  }

  void _ejecutar(Future<void> tarea) => unawaited(tarea.catchError(_error));

  Future<void> iniciar({Stream<List<ConnectivityResult>>? red}) async {
    _subs.add(consentimiento.cambios.listen(_privacidad, onError: _error));
    _privacidad(consentimiento.actual);
    _subs.add(
      repo.observarConfiguracion().listen((c) {
        _config = c;
        _programar();
      }, onError: _error),
    );
    _subs.add(
      repo.observarSesion().listen((s) {
        _sesion = s;
        _programar();
      }, onError: _error),
    );
    final cambios = red ?? Connectivity().onConnectivityChanged;
    _subs.add(
      cambios.listen((r) {
        _sinRed = r.contains(ConnectivityResult.none);
        if (!offline) _ejecutar(sincronizar());
        _programar();
      }, onError: _error),
    );
    if (red == null) {
      _sinRed = (await Connectivity().checkConnectivity()).contains(
        ConnectivityResult.none,
      );
    }
    if (!offline) await sincronizar();
  }

  void _privacidad(Consentimiento? d) {
    if (d?.otorgado == true) {
      _escaneo ??= beacons.escanear().listen((lectura) {
        _ejecutar(
          capturar(lectura).then((r) {
            if (!_cerrado) _resultados.add(r);
          }),
        );
      }, onError: _error);
    } else {
      final previo = _escaneo;
      _escaneo = null;
      if (previo != null) _ejecutar(previo.cancel());
      if (d != null) _reintentar();
    }
    _programar();
  }

  Future<String> capturar(LecturaBeacon l) {
    final d = consentimiento.actual;
    if (d == null || !d.otorgado) return Future.value('sinConsentimiento');
    if (l.rssi < -65 || l.rssi > 0) return Future.value('senalInvalida');
    final eraOffline = offline;
    Future<String> procesar() async {
      if (consentimiento.actual?.decisionId != d.decisionId) {
        return 'sinConsentimiento';
      }
      final reserva = l.puerta == Puerta.entrada
          ? await membresias.consultarReserva(repo.uid, l.instante)
          : null;
      if (consentimiento.actual?.decisionId != d.decisionId) {
        return 'sinConsentimiento';
      }
      final p = Presencia(
        id: '${repo.uid}:${repo.nuevoId()}',
        clienteId: repo.uid,
        periodo: d.decisionId,
        tipo: l.puerta == Puerta.entrada
            ? TipoPresencia.entrada
            : TipoPresencia.salida,
        fechaMs: l.instante.millisecondsSinceEpoch,
        rssi: l.rssi,
        reservaInicioMs: reserva?.inicio.millisecondsSinceEpoch,
        reservaFinMs: reserva?.fin.millisecondsSinceEpoch,
      );
      // Persistir el ID antes de la red cubre un cierre del proceso tras el commit remoto.
      await buffer.agregar(p);
      if (eraOffline || offline) {
        if (!offline && !_cerrado) _ejecutar(sincronizar());
        return 'enBuffer';
      }
      try {
        final resultado = await repo.registrar(p, diferido: false);
        await buffer.confirmar(p.id);
        return resultado;
      } catch (e) {
        if (!errorDeRed(e)) rethrow;
        _reintentar();
        return 'enBuffer';
      }
    }

    // Una escritura remota en curso nunca retrasa la persistencia de capturas sin red.
    return eraOffline ? procesar() : _serial(procesar);
  }

  void _reintentar() {
    if (_cerrado || offline || _reintento?.isActive == true) return;
    _reintento = Timer(
      const Duration(seconds: 5),
      () => _ejecutar(sincronizar()),
    );
  }

  Future<void> modoOffline(bool activo) async {
    _demoOffline = activo;
    _programar();
    if (!offline) await sincronizar();
  }

  Future<void> sincronizar() => _serial(() async {
    if (offline || _cerrado) return;
    await consentimiento.sincronizar();
    if (await buffer.leerDecisionPendiente() != null) {
      _reintentar();
      return;
    }
    for (final p in await buffer.pendientes()) {
      if (offline || _cerrado) break;
      try {
        await repo.registrar(p, diferido: true);
        await buffer.confirmar(p.id);
      } catch (e) {
        if (!errorDeRed(e)) rethrow;
        _reintentar();
        break;
      }
    }
  });

  void _programar() {
    _vencimiento?.cancel();
    final cfg = _config, s = _sesion;
    if (_cerrado ||
        offline ||
        consentimiento.actual?.otorgado != true ||
        cfg == null ||
        s == null) {
      return;
    }
    final paso = s.siguiente(cfg);
    if (paso == null) return;
    final espera = paso.fechaMs - repo.reloj().millisecondsSinceEpoch;
    _vencimiento = Timer(Duration(milliseconds: espera < 0 ? 0 : espera), () {
      _ejecutar(
        reconciliar().then(
          (_) {},
          onError: (Object e, StackTrace st) {
            if (!errorDeRed(e)) {
              _error(e, st);
              return;
            }
            if (!_cerrado) {
              _vencimiento = Timer(const Duration(seconds: 5), _programar);
            }
          },
        ),
      );
    });
  }

  /// La transacción vuelve a validar el ID de entrada y el vencimiento.
  Future<String> reconciliar({bool simularPermanencia = false}) =>
      _serial(() async {
        final s = _sesion, cfg = _config, d = consentimiento.actual;
        if (offline || cfg == null || s == null || d == null || !d.otorgado) {
          return 'sinCambio';
        }
        final paso = s.siguiente(cfg);
        if (paso == null ||
            (simularPermanencia && paso.tipo != TipoPresencia.inferida)) {
          return 'sinCambio';
        }
        final ahora = repo.reloj().millisecondsSinceEpoch;
        final evaluadoMs = simularPermanencia
            ? s.desdeConteoMs! + cfg.inferenciaMs + 1
            : ahora;
        if (paso.fechaMs > evaluadoMs) return 'sinCambio';
        final p = Presencia(
          id: '${repo.uid}:${repo.nuevoId()}',
          clienteId: repo.uid,
          periodo: d.decisionId,
          tipo: paso.tipo,
          fechaMs: simularPermanencia ? ahora : paso.fechaMs,
        );
        return repo.registrar(
          p,
          diferido: false,
          entradaEsperada: s.entradaId,
          relojDemoMs: simularPermanencia ? evaluadoMs : null,
        );
      });
  Future<void> cerrar() async {
    _cerrado = true;
    _vencimiento?.cancel();
    _reintento?.cancel();
    await _escaneo?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    await _turno;
    await _resultados.close();
  }
}
