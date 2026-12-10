import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum EstadoPermisos { pendiente, concedido, denegado, incompatible }

class PermisosProximidad {
  static const _canal = MethodChannel('ironbody/permisos_proximidad');

  bool get nativo =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<EstadoPermisos> consultar({bool solicitar = false}) async {
    if (!nativo) return EstadoPermisos.incompatible;
    final resultado = await _canal.invokeMethod<String>(
      solicitar ? 'solicitar' : 'consultar',
    );
    return EstadoPermisos.values.byName(resultado ?? 'incompatible');
  }

  Future<void> abrirAjustes() => _canal.invokeMethod<void>('ajustes');
}
