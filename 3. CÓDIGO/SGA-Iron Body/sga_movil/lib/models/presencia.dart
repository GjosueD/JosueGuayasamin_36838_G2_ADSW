enum TipoPresencia { entrada, salida, inferida, inicioClase, finGracia }

enum Puerta { entrada, salida }

typedef LecturaBeacon = ({Puerta puerta, int rssi, DateTime instante});
typedef Reserva = ({DateTime inicio, DateTime fin});

class Presencia {
  const Presencia({
    required this.id,
    required this.clienteId,
    required this.periodo,
    required this.tipo,
    required this.fechaMs,
    this.rssi,
    this.reservaInicioMs,
    this.reservaFinMs,
  });
  final String id, clienteId, periodo;
  final TipoPresencia tipo;
  final int fechaMs;
  final int? rssi, reservaInicioMs, reservaFinMs;
  Map<String, dynamic> toMap() => {
    'clienteId': clienteId,
    'periodo': periodo,
    'tipo': tipo.name,
    'fechaMs': fechaMs,
    'rssi': rssi,
    'reservaInicioMs': reservaInicioMs,
    'reservaFinMs': reservaFinMs,
  };
  factory Presencia.desde(String id, Map<String, dynamic> m) => Presencia(
    id: id,
    clienteId: m['clienteId'],
    periodo: m['periodo'],
    tipo: TipoPresencia.values.byName(m['tipo']),
    fechaMs: m['fechaMs'],
    rssi: m['rssi'],
    reservaInicioMs: m['reservaInicioMs'],
    reservaFinMs: m['reservaFinMs'],
  );
}
