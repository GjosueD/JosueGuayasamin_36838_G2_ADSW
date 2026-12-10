import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/aforo.dart';
import '../models/configuracion.dart';
import '../models/consentimiento.dart';
import '../models/presencia.dart';
import '../models/sesion.dart';

typedef Datos = Map<String, dynamic>;
typedef Medicion = ({int cantidad, DateTime? actualizadoEn});

class RepositorioSGA {
  RepositorioSGA(this.db, this.uid, {DateTime Function()? reloj})
    : reloj = reloj ?? DateTime.now;
  final FirebaseFirestore db;
  final String uid;
  final DateTime Function() reloj;
  DocumentReference<Datos> get _config => db.doc('configuracion/general');
  DocumentReference<Datos> get _aforo =>
      db.doc('aforo_actual/area_musculacion');
  DocumentReference<Datos> get _cons =>
      db.collection('consentimientos').doc(uid);
  DocumentReference<Datos> get _ses => db.collection('sesiones').doc(uid);
  String nuevoId() => db.collection('presencias').doc().id;

  Stream<Consentimiento?> observarConsentimiento() => _cons.snapshots().map(
    (s) => s.exists ? Consentimiento.desde(s.data()!) : null,
  );
  Stream<Sesion?> observarSesion() =>
      _ses.snapshots().map((s) => s.exists ? Sesion.desde(s.data()!) : null);
  Stream<Configuracion> observarConfiguracion() => _config
      .snapshots()
      .where((s) => s.exists)
      .map((s) => Configuracion.desde(s.data()!));
  Stream<Medicion> observarConteo() =>
      _aforo.snapshots().where((s) => s.exists).map((s) {
        final m = s.data()!;
        return (
          cantidad: m['cantidad'] as int,
          actualizadoEn: (m['actualizadoEn'] as Timestamp?)?.toDate(),
        );
      });
  Stream<List<MuestraFranja>> observarHistorial({int limite = 24}) => db
      .collection('historial_franjas')
      .orderBy('actualizadoEn', descending: true)
      .limit(limite)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs.reversed)
            if (d['actualizadoEn'] is Timestamp)
              (
                franja: d.id,
                cantidad: d['cantidad'] as int,
                actualizadoEn: (d['actualizadoEn'] as Timestamp).toDate(),
              ),
        ],
      );

  static String franjaDe(DateTime instante) {
    final local = instante.toUtc().subtract(const Duration(hours: 5));
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${dos(local.month)}-${dos(local.day)}_${dos(local.hour)}';
  }

  /// Todas las lecturas de la transacción preceden a sus escrituras.
  Future<void> _aplicarSesion(
    Transaction tx,
    Sesion? anterior,
    Sesion siguiente, {
    String? eventoId,
  }) async {
    final delta =
        (siguiente.cuenta ? 1 : 0) - (anterior?.cuenta == true ? 1 : 0);
    if (delta != 0) {
      final actual = (await tx.get(_aforo)).data();
      if (actual == null) {
        throw StateError('Inicializar aforo_actual/area_musculacion');
      }
      final cantidad = (actual['cantidad'] as int) + delta;
      if (cantidad < 0) throw StateError('Conteo inconsistente');
      final franja = franjaDe(reloj());
      final muestra = {
        'cantidad': cantidad,
        'actualizadoEn': FieldValue.serverTimestamp(),
      };
      tx.set(_aforo, {...muestra, 'franja': franja});
      tx.set(db.collection('historial_franjas').doc(franja), muestra);
    }
    tx.set(_ses, {...siguiente.toMap(), 'ultimoEventoId': eventoId});
  }

  Future<Consentimiento> decidir(Consentimiento nueva) =>
      db.runTransaction((tx) async {
        final dato = (await tx.get(_cons)).data();
        final previa = dato == null ? null : Consentimiento.desde(dato);
        if (previa != null &&
            (previa.decisionId == nueva.decisionId ||
                previa.fechaMs > nueva.fechaMs ||
                (previa.otorgado && nueva.otorgado))) {
          return previa;
        }
        if (!nueva.otorgado) {
          final s = (await tx.get(_ses)).data();
          if (s != null) {
            final sesion = Sesion.desde(s);
            if (sesion.abierta) {
              await _aplicarSesion(
                tx,
                sesion,
                sesion.cerrar(
                  nueva.fechaMs.clamp(sesion.ultimaMs, 0x1FFFFFFFFFFFFF),
                ),
              );
            }
          }
        }
        if (previa?.otorgado == true) {
          tx.update(_cons.collection('periodos').doc(previa!.decisionId), {
            'hastaMs': nueva.fechaMs,
          });
        }
        if (nueva.otorgado) {
          tx.set(_cons.collection('periodos').doc(nueva.decisionId), {
            'desdeMs': nueva.fechaMs,
            'hastaMs': null,
          });
        }
        tx.set(_cons, nueva.toMap());
        return nueva;
      });

  /// Un reintento con el mismo ID es inocuo aun si se perdió la confirmación.
  Future<String> registrar(
    Presencia evento, {
    required bool diferido,
    String? entradaEsperada,
    int? relojDemoMs,
  }) => db.runTransaction((tx) async {
    if (evento.clienteId != uid) throw ArgumentError('UID incompatible');
    final ref = db.collection('presencias').doc(evento.id);
    final anterior = (await tx.get(ref)).data();
    if (anterior != null) return anterior['resultado'] as String;
    final p = (await tx.get(_cons.collection('periodos').doc(evento.periodo)))
        .data();
    if (p == null ||
        evento.fechaMs < p['desdeMs'] ||
        (p['hastaMs'] != null && evento.fechaMs >= p['hastaMs'])) {
      return 'sinConsentimiento';
    }
    final consentimiento = (await tx.get(_cons)).data();
    final historico =
        diferido ||
        consentimiento?['decisionId'] != evento.periodo ||
        consentimiento?['estado'] != 'Otorgado';
    String resultado = 'historico';
    if (!historico) {
      final raw = (await tx.get(_ses)).data();
      final sesion = raw == null ? null : Sesion.desde(raw);
      final config = Configuracion.desde((await tx.get(_config)).data()!);
      final siguiente = Sesion.transicion(
        evento,
        sesion,
        config,
        entradaEsperada,
        relojDemoMs,
      );
      resultado = siguiente == null ? 'ignorado' : 'aplicado';
      if (siguiente != null) {
        await _aplicarSesion(tx, sesion, siguiente, eventoId: evento.id);
      }
    }
    tx.set(ref, {
      ...evento.toMap(),
      'resultado': resultado,
      'diferido': historico,
      'relojDemoMs': relojDemoMs,
      'registradoEn': FieldValue.serverTimestamp(),
    });
    return resultado;
  });
}
