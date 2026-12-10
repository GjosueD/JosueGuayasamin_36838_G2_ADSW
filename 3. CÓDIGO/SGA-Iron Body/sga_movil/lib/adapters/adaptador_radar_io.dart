import '../models/presencia.dart';
import 'fuentes.dart';

/// El puente de plataforma entregará tramas del SDK y detendrá Radar al cancelar.
class AdaptadorRadarIO implements FuenteBeaconBLE {
  AdaptadorRadarIO(
    this.abrirPuente, {
    required this.uuidEntrada,
    required this.uuidSalida,
  });
  final Stream<Map<String, dynamic>> Function() abrirPuente;
  final String uuidEntrada, uuidSalida;
  @override
  Stream<LecturaBeacon> escanear() => abrirPuente()
      .where((t) => t['uuid'] == uuidEntrada || t['uuid'] == uuidSalida)
      .map(
        (t) => (
          puerta: t['uuid'] == uuidEntrada ? Puerta.entrada : Puerta.salida,
          rssi: t['rssi'] as int,
          instante: DateTime.fromMillisecondsSinceEpoch(
            t['fechaMs'] as int,
            isUtc: true,
          ),
        ),
      );
}
