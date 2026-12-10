import '../models/presencia.dart';

abstract interface class FuenteBeaconBLE {
  /// La suscripción activa la fuente. Cancelarla libera el escaneo.
  Stream<LecturaBeacon> escanear();
}

abstract interface class FuenteMembresias {
  Future<Reserva?> consultarReserva(String clienteId, DateTime instante);
}
