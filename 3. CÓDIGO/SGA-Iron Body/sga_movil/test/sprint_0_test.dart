import 'dart:async';
import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sga_movil/adapters/adaptador_beacon_simulado.dart';
import 'package:sga_movil/adapters/adaptador_membresias_simulado.dart';
import 'package:sga_movil/models/aforo.dart';
import 'package:sga_movil/models/configuracion.dart';
import 'package:sga_movil/models/consentimiento.dart';
import 'package:sga_movil/models/presencia.dart';
import 'package:sga_movil/models/sesion.dart';
import 'package:sga_movil/repositories/buffer_offline.dart';
import 'package:sga_movil/repositories/repositorio_sga.dart';
import 'package:sga_movil/services/control_calculo_aforo.dart';
import 'package:sga_movil/services/control_consentimiento_lopdp.dart';
import 'package:sga_movil/services/control_presencia_ble.dart';

class PreferenciasPrueba extends Fake implements SharedPreferencesAsync {
  final datos = <String, String>{};
  @override
  Future<String?> getString(String key) async => datos[key];
  @override
  Future<void> setString(String key, String value) async {
    datos[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    datos.remove(key);
  }
}

void main() {
  late FakeFirebaseFirestore db;
  late RepositorioSGA repo;
  late BufferOffline buffer;
  late PreferenciasPrueba prefs;
  late ControlConsentimientoLOPDP privacidad;
  late ControlPresenciaBLE control;
  late AdaptadorBeaconSimulado beacon;
  late DateTime ahora;
  late Map<String, dynamic> config;
  const uid = 'general';
  Future<int> cantidad() async =>
      (await db.doc('aforo_actual/area_musculacion').get()).get('cantidad');
  Future<String> leer(Puerta puerta, {int rssi = -65, DateTime? fecha}) =>
      control.capturar((puerta: puerta, rssi: rssi, instante: fecha ?? ahora));
  Future<void> autorizar() async {
    await privacidad.decidir(EstadoConsentimiento.otorgado);
    ahora = ahora.add(const Duration(seconds: 1));
  }

  setUp(() async {
    ahora = DateTime.utc(2026, 12, 9, 13);
    config = {
      'capacidadMax': 180,
      'umbralModerado': 60,
      'umbralAlerta': 80,
      'umbralLleno': 100,
      'graciaClaseMin': 30,
      'salidaInferidaHoras': 3,
    };
    db = FakeFirebaseFirestore();
    await db.doc('configuracion/general').set(config);
    await db.doc('aforo_actual/area_musculacion').set({
      'cantidad': 0,
      'actualizadoEn': null,
      'franja': null,
    });
    repo = RepositorioSGA(db, uid, reloj: () => ahora);
    prefs = PreferenciasPrueba();
    buffer = BufferOffline(uid, prefs, reloj: () => ahora);
    privacidad = ControlConsentimientoLOPDP(repo, buffer);
    beacon = AdaptadorBeaconSimulado();
    control = ControlPresenciaBLE(
      repo,
      buffer,
      privacidad,
      beacon,
      AdaptadorMembresiasSimulado.demo(
        uidGeneral: uid,
        uidClase: 'clase',
        inicioDemo: ahora,
      ),
    );
    await privacidad.iniciar();
    await control.iniciar(red: const Stream.empty());
    await Future<void>.delayed(Duration.zero);
  });
  tearDown(() async {
    await control.cerrar();
    await privacidad.cerrar();
    await beacon.cerrar();
  });

  test(
    'HU7: consentimiento vincula la fuente y revocar cierra la sesión',
    () async {
      expect(beacon.emitir(Puerta.entrada, -40), isFalse);
      await privacidad.decidir(EstadoConsentimiento.rechazado);
      expect(await leer(Puerta.entrada), 'sinConsentimiento');
      await autorizar();
      final resultado = control.resultados.first;
      expect(beacon.emitir(Puerta.entrada, -65, instante: ahora), isTrue);
      expect(await resultado, 'aplicado');
      expect(await cantidad(), 1);
      final revocacion = privacidad.decidir(EstadoConsentimiento.revocado);
      expect(beacon.emitir(Puerta.entrada, -40), isFalse);
      await revocacion;
      expect(await cantidad(), 0);
      expect(
        (await ControlCalculoAforo(repo).observar().first).semaforo,
        Semaforo.libre,
      );
      expect(
        (await db.doc('consentimientos/general').get()).get('estado'),
        'Revocado',
      );
    },
  );

  test('HU1: umbral inclusivo, rebotes y salida doble', () async {
    await autorizar();
    expect(await leer(Puerta.entrada, rssi: -66), 'senalInvalida');
    expect((await db.collection('presencias').get()).size, 0);
    expect(await leer(Puerta.entrada), 'aplicado');
    expect(await leer(Puerta.entrada), 'ignorado');
    expect(await cantidad(), 1);
    expect(await leer(Puerta.salida), 'aplicado');
    expect(await leer(Puerta.salida), 'ignorado');
    expect(await cantidad(), 0);
  });

  test(
    'HU1: replay cronológico, reinicio, idempotencia y aforo en vivo',
    () async {
      await autorizar();
      await leer(Puerta.entrada);
      await control.modoOffline(true);
      final temprano = ahora.add(const Duration(minutes: 1));
      ahora = ahora.add(const Duration(minutes: 5));
      expect(await leer(Puerta.salida), 'enBuffer');
      expect(await leer(Puerta.entrada, fecha: temprano), 'enBuffer');
      final recuperados = await BufferOffline(
        uid,
        prefs,
        reloj: () => ahora,
      ).pendientes();
      expect(recuperados.map((e) => e.tipo), [
        TipoPresencia.entrada,
        TipoPresencia.salida,
      ]);
      await control.modoOffline(false);
      expect(await buffer.pendientes(), isEmpty);
      expect(await cantidad(), 1);
      expect(
        await repo.registrar(recuperados.first, diferido: true),
        'historico',
      );
      final historicos = await db
          .collection('presencias')
          .where('diferido', isEqualTo: true)
          .get();
      expect(historicos.size, 2);
      expect(
        historicos.docs.every((d) => d['resultado'] == 'historico'),
        isTrue,
      );
      expect((await repo.observarHistorial().first).single.cantidad, 1);
    },
  );

  test(
    'HU7: revocación sin red y auditoría de un evento anterior autorizado',
    () async {
      await autorizar();
      await leer(Puerta.entrada);
      await control.modoOffline(true);
      await leer(Puerta.salida);
      ahora = ahora.add(const Duration(minutes: 1));
      await privacidad.decidir(EstadoConsentimiento.revocado, offline: true);
      expect(
        (await buffer.leerDecisionPendiente())?.estado,
        EstadoConsentimiento.revocado,
      );
      expect(await leer(Puerta.entrada), 'sinConsentimiento');
      await control.modoOffline(false);
      expect(await cantidad(), 0);
      expect(await buffer.pendientes(), isEmpty);
      expect(
        (await db
                .collection('presencias')
                .where('resultado', isEqualTo: 'historico')
                .get())
            .size,
        1,
      );
    },
  );

  test(
    'HU1: 30 minutos post-clase y 3 horas desde inicio del conteo',
    () async {
      await autorizar();
      final periodo = privacidad.actual!.decisionId;
      final fin = ahora.add(const Duration(minutes: 40));
      final p = Presencia(
        id: 'general:clase',
        clienteId: uid,
        periodo: periodo,
        tipo: TipoPresencia.entrada,
        fechaMs: ahora.millisecondsSinceEpoch,
        rssi: -60,
        reservaInicioMs: ahora.millisecondsSinceEpoch,
        reservaFinMs: fin.millisecondsSinceEpoch,
      );
      await repo.registrar(p, diferido: false);
      await Future<void>.delayed(Duration.zero);
      expect(await cantidad(), 0);
      ahora = fin.add(const Duration(minutes: 29, seconds: 59));
      expect(await control.reconciliar(), 'sinCambio');
      ahora = ahora.add(const Duration(seconds: 1));
      expect(await control.reconciliar(), 'aplicado');
      expect(await cantidad(), 1);
      await Future<void>.delayed(Duration.zero);
      ahora = ahora.add(const Duration(hours: 2, minutes: 59));
      expect(await control.reconciliar(), 'sinCambio');
      ahora = ahora.add(const Duration(minutes: 1));
      expect(await control.reconciliar(), 'aplicado');
      expect(await cantidad(), 0);
    },
  );

  test(
    'HU1: llegada anticipada deja de contar cinco minutos antes de clase',
    () {
      final inicio = ahora
          .add(const Duration(minutes: 21))
          .millisecondsSinceEpoch;
      final p = Presencia(
        id: 'i',
        clienteId: uid,
        periodo: 'd',
        tipo: TipoPresencia.entrada,
        fechaMs: ahora.millisecondsSinceEpoch,
        reservaInicioMs: inicio,
        reservaFinMs: inicio + 3600000,
      );
      final s = Sesion.abrir(p, const Configuracion());
      expect(s.cuenta, isTrue);
      expect(s.siguiente(const Configuracion()), (
        tipo: TipoPresencia.inicioClase,
        fechaMs: inicio - 300000,
      ));
    },
  );

  test('HU1: simulación de permanencia aplica la inferencia una vez', () async {
    await autorizar();
    await leer(Puerta.entrada);
    await Future<void>.delayed(Duration.zero);
    expect(await control.reconciliar(simularPermanencia: true), 'aplicado');
    expect(await cantidad(), 0);
    expect(
      (await db
              .collection('presencias')
              .where('tipo', isEqualTo: 'inferida')
              .get())
          .size,
      1,
    );
  });

  test('HU1: una reconciliación retrasada conserva la visita nueva', () async {
    await autorizar();
    await leer(Puerta.entrada);
    final primera = (await repo.observarSesion().first)!;
    await leer(Puerta.salida);
    ahora = ahora.add(const Duration(minutes: 10));
    await leer(Puerta.entrada);
    final evento = Presencia(
      id: 'general:inferenciaAnterior',
      clienteId: uid,
      periodo: privacidad.actual!.decisionId,
      tipo: TipoPresencia.inferida,
      fechaMs: primera.siguiente(const Configuracion())!.fechaMs,
    );
    expect(
      await repo.registrar(
        evento,
        diferido: false,
        entradaEsperada: primera.entradaId,
      ),
      'ignorado',
    );
    expect(await cantidad(), 1);
    expect(
      (await repo.observarSesion().first)!.entradaId,
      isNot(primera.entradaId),
    );
  });

  test('RNF-FIA-04: retención de 30 días y capacidad de 1000 sin expulsar pendientes vigentes', () async {
    final t = ahora.millisecondsSinceEpoch;
    Presencia evento(String id, int ms) => Presencia(
      id: id,
      clienteId: uid,
      periodo: 'd',
      tipo: TipoPresencia.entrada,
      fechaMs: ms,
      rssi: -65,
    );
    final lista = [for (var i = 0; i < 1000; i++) evento('e$i', t)];
    prefs.datos['sga.v1.general.cola'] = jsonEncode([
      for (final e in lista) {'id': e.id, ...e.toMap()},
    ]);
    await expectLater(buffer.agregar(evento('extra', t)), throwsStateError);
    expect((await buffer.pendientes()).length, 1000);
    ahora = ahora.add(const Duration(days: 30));
    expect((await buffer.pendientes()).length, 1000);
    ahora = ahora.add(const Duration(milliseconds: 1));
    expect(await buffer.pendientes(), isEmpty);
  });

  test(
    'HU2: 120/180, redondeo, fronteras y cambios de configuración observables',
    () async {
      final aforo = ControlCalculoAforo(repo);
      await db.doc('aforo_actual/area_musculacion').update({'cantidad': 120});
      final a = await aforo.observar().first;
      expect(a.porcentaje.round(), 67);
      expect(a.semaforo, Semaforo.moderado);
      final actualizado = aforo.observar().firstWhere(
        (v) => v.configuracion.capacidadMax == 120,
      );
      await db.doc('configuracion/general').update({'capacidadMax': 120});
      expect((await actualizado).semaforo, Semaforo.lleno);
      expect(Aforo(107, const Configuracion(), null).semaforo, Semaforo.libre);
      expect(
        Aforo(108, const Configuracion(), null).semaforo,
        Semaforo.moderado,
      );
      expect(
        RepositorioSGA.franjaDe(DateTime.utc(2026, 12, 9, 4)),
        '2026-12-08_23',
      );
    },
  );
}
