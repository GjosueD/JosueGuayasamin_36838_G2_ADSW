import 'dart:async';

import '../models/presencia.dart';
import 'fuentes.dart';

class AdaptadorBeaconSimulado implements FuenteBeaconBLE {
  final _lecturas = StreamController<LecturaBeacon>.broadcast(sync: true);
  @override
  Stream<LecturaBeacon> escanear() => _lecturas.stream;
  bool emitir(Puerta puerta, int rssi, {DateTime? instante}) {
    RangeError.checkValueInInterval(rssi, -90, -40, 'rssi');
    if (!_lecturas.hasListener) return false;
    _lecturas.add((
      puerta: puerta,
      rssi: rssi,
      instante: instante ?? DateTime.now(),
    ));
    return true;
  }

  Future<void> cerrar() => _lecturas.close();
}
