import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adapters/fuentes.dart';
import 'repositories/buffer_offline.dart';
import 'repositories/repositorio_sga.dart';
import 'services/control_calculo_aforo.dart';
import 'services/control_consentimiento_lopdp.dart';
import 'services/control_presencia_ble.dart';

/// Punto de composición de la app después del inicio de sesión en Firebase.
class ServiciosSGA {
  ServiciosSGA._(this.consentimiento, this.presencia, this.aforo);
  final ControlConsentimientoLOPDP consentimiento;
  final ControlPresenciaBLE presencia;
  final ControlCalculoAforo aforo;

  static Future<ServiciosSGA> paraSocioActual({
    required FuenteBeaconBLE beacons,
    required FuenteMembresias membresias,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw StateError('Iniciar sesión para abrir SGA');
    final repo = RepositorioSGA(FirebaseFirestore.instance, uid);
    final buffer = BufferOffline(uid, SharedPreferencesAsync());
    final consentimiento = ControlConsentimientoLOPDP(repo, buffer);
    final presencia = ControlPresenciaBLE(
      repo,
      buffer,
      consentimiento,
      beacons,
      membresias,
    );
    final servicios = ServiciosSGA._(
      consentimiento,
      presencia,
      ControlCalculoAforo(repo),
    );
    try {
      await consentimiento.iniciar();
      await presencia.iniciar();
      return servicios;
    } catch (_) {
      await servicios.cerrar();
      rethrow;
    }
  }

  /// Cerrar las suscripciones antes de salir o cambiar al siguiente cliente demo.
  Future<void> cerrar() async {
    await presencia.cerrar();
    await consentimiento.cerrar();
  }
}
