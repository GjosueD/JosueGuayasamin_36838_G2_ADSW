import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/consentimiento.dart';
import '../models/presencia.dart';

/// Una instancia por cuenta y proceso. Las operaciones de la cola se serializan.
class BufferOffline {
  BufferOffline(this.uid, this.prefs, {DateTime Function()? reloj})
    : reloj = reloj ?? DateTime.now;
  final String uid;
  final SharedPreferencesAsync prefs;
  final DateTime Function() reloj;
  String get _clave => 'sga.v1.$uid';
  Future<void> _turno = Future.value();
  Future<T> _serial<T>(Future<T> Function() trabajo) {
    final actual = _turno.then((_) => trabajo());
    _turno = actual.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return actual;
  }

  Future<List<Presencia>> _leer() async {
    final datos =
        jsonDecode(await prefs.getString('$_clave.cola') ?? '[]') as List;
    final limite = reloj()
        .subtract(const Duration(days: 30))
        .millisecondsSinceEpoch;
    final vigentes = <Presencia>[
      for (final m in datos)
        if (m['fechaMs'] >= limite) Presencia.desde(m['id'], m),
    ];
    if (vigentes.length != datos.length) await _guardar(vigentes);
    return vigentes;
  }

  Future<void> _guardar(List<Presencia> eventos) => prefs.setString(
    '$_clave.cola',
    jsonEncode([
      for (final e in eventos) {'id': e.id, ...e.toMap()},
    ]),
  );
  Future<void> agregar(Presencia evento) => _serial(() async {
    if (evento.clienteId != uid) throw ArgumentError('Evento de otra cuenta');
    final lista = await _leer();
    if (lista.any((e) => e.id == evento.id)) return;
    if (lista.length >= 1000) {
      throw StateError(
        'Buffer lleno (1.000 eventos). Reconectar para sincronizar.',
      );
    }
    // Inserción estable también cuando dos capturas comparten milisegundo.
    final indice = lista.indexWhere((e) => e.fechaMs > evento.fechaMs);
    lista.insert(indice < 0 ? lista.length : indice, evento);
    await _guardar(lista);
  });
  Future<List<Presencia>> pendientes() => _serial(_leer);
  Future<void> confirmar(String id) => _serial(() async {
    final lista = await _leer();
    lista.removeWhere((e) => e.id == id);
    await _guardar(lista);
  });

  Future<Consentimiento?> leerDecisionPendiente() async {
    final dato = await prefs.getString('$_clave.decision');
    return dato == null ? null : Consentimiento.desde(jsonDecode(dato));
  }

  Future<void> guardarDecision(Consentimiento decision) =>
      prefs.setString('$_clave.decision', jsonEncode(decision.toMap()));
  Future<void> confirmarDecision() => prefs.remove('$_clave.decision');
}
