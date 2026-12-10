import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import '../models/consentimiento.dart';
import '../repositories/buffer_offline.dart';
import '../repositories/repositorio_sga.dart';

bool errorDeRed(Object e) =>
    e is FirebaseException &&
    [
      'unavailable',
      'deadline-exceeded',
      'network-request-failed',
    ].contains(e.code);

class ControlConsentimientoLOPDP {
  ControlConsentimientoLOPDP(this.repo, this.buffer);
  final RepositorioSGA repo;
  final BufferOffline buffer;
  final _cambios = StreamController<Consentimiento?>.broadcast(sync: true);
  Consentimiento? _remoto, _pendiente;
  Consentimiento? get actual => _pendiente ?? _remoto;
  Stream<Consentimiento?> get cambios => _cambios.stream;
  StreamSubscription<Consentimiento?>? _suscripcion;
  Future<void> _turno = Future.value();

  Future<void> iniciar() async {
    _pendiente = await buffer.leerDecisionPendiente();
    _suscripcion = repo.observarConsentimiento().listen(
      (c) {
        _remoto = c;
        _cambios.add(actual);
      },
      onError: (Object e, StackTrace st) {
        _remoto = null;
        _cambios.add(actual);
        _cambios.addError(e, st);
      },
    );
  }

  Future<void> _serial(Future<void> Function() trabajo) {
    final f = _turno.then((_) => trabajo());
    _turno = f.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return f;
  }

  Future<void> decidir(EstadoConsentimiento estado, {bool offline = false}) {
    final d = Consentimiento(
      estado,
      repo.reloj().millisecondsSinceEpoch,
      repo.nuevoId(),
    );
    if (!d.otorgado) {
      // Suspender el sensor antes del primer await, incluso durante una escritura en curso.
      _pendiente = d;
      _cambios.add(d);
    }
    return _serial(() async {
      if (!d.otorgado) {
        await buffer.guardarDecision(d);
        if (!offline) await _enviarPendiente(d);
      } else {
        if (offline) {
          throw StateError('Conectar para confirmar la autorización');
        }
        final previa = await buffer.leerDecisionPendiente();
        if (previa != null) {
          await _enviarPendiente(previa);
          if (await buffer.leerDecisionPendiente() != null) {
            throw StateError('Decisión pendiente de sincronización');
          }
        }
        _remoto = await repo.decidir(d);
        _cambios.add(actual);
      }
    });
  }

  Future<void> _enviarPendiente(Consentimiento d) async {
    try {
      _remoto = await repo.decidir(d);
    } catch (e) {
      if (errorDeRed(e)) return;
      rethrow;
    }
    await buffer.confirmarDecision();
    if (_pendiente?.decisionId == d.decisionId) _pendiente = null;
    _cambios.add(actual);
  }

  Future<void> sincronizar() => _serial(() async {
    final d = await buffer.leerDecisionPendiente();
    if (d != null) await _enviarPendiente(d);
  });
  Future<void> cerrar() async {
    await _suscripcion?.cancel();
    await _turno;
    await _cambios.close();
  }
}
