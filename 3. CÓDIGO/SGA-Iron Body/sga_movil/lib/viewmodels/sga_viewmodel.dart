import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../adapters/adaptador_beacon_simulado.dart';
import '../adapters/adaptador_membresias_simulado.dart';
import '../models/aforo.dart';
import '../models/consentimiento.dart';
import '../models/presencia.dart';
import '../servicios_sga.dart';

enum SocioDemo {
  general('Ana · Musculación', 'general@ironbody.test'),
  clase('Luis · Clase particular', 'clase@ironbody.test');

  const SocioDemo(this.nombre, this.correo);
  final String nombre, correo;
}

class SgaViewModel extends ChangeNotifier {
  SgaViewModel(this.auth, {required this.local});
  final FirebaseAuth auth;
  final bool local;
  final _inicioDemo = DateTime.now();
  final _suscripciones = <StreamSubscription<dynamic>>[];
  ServiciosSGA? _servicios;
  AdaptadorBeaconSimulado? _beacon;
  bool _disposed = false;
  bool ocupado = false;
  bool offlineDemo = false;
  String? aviso;
  String? error;
  SocioDemo? socio;
  Aforo? aforo;
  List<MuestraFranja> historial = [];
  Consentimiento? get consentimiento => _servicios?.consentimiento.actual;
  bool get conectado => _servicios != null;
  String get nombre => socio?.nombre ?? auth.currentUser?.email ?? 'Socio';

  void _actualizar() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _accion(Future<void> Function() proceso) async {
    if (ocupado || _disposed) return;
    ocupado = true;
    aviso = error = null;
    _actualizar();
    try {
      await proceso();
    } on FirebaseAuthException catch (e) {
      error = switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' =>
          local
              ? 'Prepara las cuentas del emulador antes de entrar.'
              : 'Revisa el correo y la contraseña.',
        _ => 'Acceso a Firebase: ${e.message ?? e.code}',
      };
    } catch (e) {
      error = e is StateError ? e.message : e.toString();
    } finally {
      ocupado = false;
      _actualizar();
    }
  }

  Future<void> seleccionar(SocioDemo opcion) =>
      entrar(opcion.correo, 'IronBodyDemo0', demo: opcion);

  Future<void> entrar(String correo, String clave, {SocioDemo? demo}) =>
      _accion(() async {
        await _desvincular();
        final usuario = await auth.signInWithEmailAndPassword(
          email: correo.trim(),
          password: clave,
        );
        final uid = usuario.user!.uid;
        final clase =
            demo == SocioDemo.clase ||
            uid == const String.fromEnvironment('SGA_UID_CLASE');
        final inicio = _inicioDemo.subtract(const Duration(minutes: 10));
        final fin = _inicioDemo.add(const Duration(minutes: 50));
        final membresias = AdaptadorMembresiasSimulado({
          uid: clase ? (inicio: inicio, fin: fin) : null,
        });
        final beacon = AdaptadorBeaconSimulado();
        final ServiciosSGA servicios;
        try {
          servicios = await ServiciosSGA.paraSocioActual(
            beacons: beacon,
            membresias: membresias,
          );
        } catch (_) {
          await beacon.cerrar();
          await auth.signOut();
          rethrow;
        }
        _beacon = beacon;
        _servicios = servicios;
        socio = demo;
        offlineDemo = false;
        _suscripciones.addAll([
          servicios.aforo.observar().listen((a) {
            aforo = a;
            _actualizar();
          }, onError: _error),
          servicios.aforo.historial().listen((h) {
            historial = h;
            _actualizar();
          }, onError: _error),
          servicios.consentimiento.cambios.listen(
            (_) => _actualizar(),
            onError: _error,
          ),
          servicios.presencia.resultados.listen((r) {
            aviso = _texto(r);
            _actualizar();
          }, onError: _error),
        ]);
      });

  void _error(Object e) {
    error = e.toString();
    _actualizar();
  }

  Future<void> salir() => _accion(() async {
    await _desvincular();
    await auth.signOut();
  });

  Future<void> _desvincular() async {
    for (final s in _suscripciones) {
      await s.cancel();
    }
    _suscripciones.clear();
    await _servicios?.cerrar();
    await _beacon?.cerrar();
    _beacon = null;
    _servicios = null;
    socio = null;
    aforo = null;
    historial = [];
  }

  Future<void> decidir(EstadoConsentimiento estado) => _accion(() async {
    final s = _servicios!;
    await s.consentimiento.decidir(estado, offline: s.presencia.offline);
    aviso = 'Consentimiento ${estado.valor.toLowerCase()}.';
  });

  Future<void> modoOffline(bool activo) => _accion(() async {
    offlineDemo = activo;
    await _servicios!.presencia.modoOffline(activo);
    aviso = activo
        ? 'Los eventos quedan en el dispositivo.'
        : 'Cola revisada para sincronización.';
  });

  Future<void> emitir(Puerta puerta, int rssi) => _accion(() async {
    final s = _servicios!;
    if (consentimiento?.otorgado != true) {
      aviso = _texto('sinConsentimiento');
      return;
    }
    final completer = Completer<String>();
    final reporte = s.presencia.resultados.listen(
      (r) {
        if (!completer.isCompleted) completer.complete(r);
      },
      onError: (Object e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
    );
    try {
      if (_beacon!.emitir(puerta, rssi)) {
        aviso = _texto(
          await completer.future.timeout(const Duration(seconds: 20)),
        );
      } else {
        aviso = _texto('sinConsentimiento');
      }
    } finally {
      await reporte.cancel();
    }
  });

  Future<void> simularPermanencia() => _accion(() async {
    aviso = _texto(
      await _servicios!.presencia.reconciliar(simularPermanencia: true),
    );
  });

  String _texto(String resultado) => switch (resultado) {
    'aplicado' => 'Presencia actualizada.',
    'ignorado' => 'La señal no cambia la sesión actual.',
    'sinConsentimiento' => 'La detección requiere consentimiento otorgado.',
    'senalInvalida' => 'Señal descartada. El umbral es −65 dBm.',
    'enBuffer' => 'Evento guardado en el buffer local.',
    'historico' => 'Evento registrado en auditoría.',
    _ => 'Sin cambios. Comprueba que exista una sesión activa en musculación.',
  };

  @override
  void dispose() {
    _disposed = true;
    unawaited(_desvincular());
    super.dispose();
  }
}
