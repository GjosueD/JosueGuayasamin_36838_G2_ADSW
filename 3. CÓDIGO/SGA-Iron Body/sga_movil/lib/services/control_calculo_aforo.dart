import 'dart:async';

import '../models/aforo.dart';
import '../models/configuracion.dart';
import '../repositories/repositorio_sga.dart';

class ControlCalculoAforo {
  ControlCalculoAforo(this.repo);
  final RepositorioSGA repo;
  Stream<List<MuestraFranja>> historial({int limite = 24}) =>
      repo.observarHistorial(limite: limite);

  /// Cada suscriptor obtiene los valores iniciales y las actualizaciones de ambos documentos.
  Stream<Aforo> observar() => Stream.multi((salida) {
    Configuracion? cfg;
    Medicion? medida;
    void emitir() {
      final c = cfg, m = medida;
      if (c != null && m != null) {
        salida.add(Aforo(m.cantidad, c, m.actualizadoEn));
      }
    }

    final a = repo.observarConfiguracion().listen((c) {
      cfg = c;
      emitir();
    }, onError: salida.addError);
    final b = repo.observarConteo().listen((m) {
      medida = m;
      emitir();
    }, onError: salida.addError);
    salida.onCancel = () async {
      await a.cancel();
      await b.cancel();
    };
  });
}
