import '../models/presencia.dart';
import 'fuentes.dart';

class AdaptadorMembresiasSimulado implements FuenteMembresias {
  AdaptadorMembresiasSimulado(Map<String, Reserva?> clientes)
    : clientes = Map.unmodifiable(clientes);

  /// Pasar los UID de las cuentas demo creadas en Firebase Auth.
  factory AdaptadorMembresiasSimulado.demo({
    required String uidGeneral,
    required String uidClase,
    required DateTime inicioDemo,
  }) => AdaptadorMembresiasSimulado({
    uidGeneral: null,
    uidClase: (
      inicio: inicioDemo.subtract(const Duration(minutes: 10)),
      fin: inicioDemo.add(const Duration(minutes: 50)),
    ),
  });
  final Map<String, Reserva?> clientes;
  @override
  Future<Reserva?> consultarReserva(String clienteId, DateTime instante) async {
    if (!clientes.containsKey(clienteId)) {
      throw StateError('Cliente sin membresía de prueba');
    }
    return clientes[clienteId];
  }
}
