import 'package:cloud_firestore/cloud_firestore.dart';

import 'fuentes.dart';

class AdaptadorPadronMembresias implements FuenteEstadoMembresias {
  AdaptadorPadronMembresias(this.db);
  final FirebaseFirestore db;

  @override
  Future<EstadoMembresia?> consultarEstado(String correo) async {
    final dato =
        (await db
                .collection('membresias_lectura')
                .doc(correo)
                .get(const GetOptions(source: Source.server)))
            .data();
    if (dato == null) return null;
    return (
      nombre: dato['nombre'] as String,
      estado: dato['estado'] as String,
      vencimientoMs: dato['vencimientoMs'] as int,
      actualizadoMs: dato['actualizadoMs'] as int,
    );
  }
}
