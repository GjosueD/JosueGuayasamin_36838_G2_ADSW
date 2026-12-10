import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../adapters/fuentes.dart';

class ControlCuentaCliente {
  ControlCuentaCliente(this.db, this.padron);
  final FirebaseFirestore db;
  final FuenteEstadoMembresias padron;

  Future<void> activar(User usuario) async {
    final correo = usuario.email;
    if (correo == null) {
      throw StateError('La cuenta requiere un correo válido.');
    }
    final cliente = db.collection('clientes').doc(usuario.uid);
    if ((await cliente.get(const GetOptions(source: Source.server))).exists) {
      return;
    }
    final m = await padron.consultarEstado(correo);
    if (m == null) {
      throw StateError('No encontramos una membresía asociada al correo.');
    }
    final ahora = DateTime.now().millisecondsSinceEpoch;
    if (m.actualizadoMs > ahora || ahora - m.actualizadoMs > 86400000) {
      throw StateError(
        'El padrón requiere una actualización. Intenta de nuevo después.',
      );
    }
    if (m.estado != 'Vigente' || m.vencimientoMs <= ahora) {
      throw StateError('Solo se pueden activar socios con membresía vigente.');
    }
    await db.runTransaction((tx) async {
      if ((await tx.get(cliente)).exists) return;
      tx.set(cliente, {
        'correo': correo,
        'nombre': m.nombre,
        'activadoEn': FieldValue.serverTimestamp(),
      });
    });
  }
}
