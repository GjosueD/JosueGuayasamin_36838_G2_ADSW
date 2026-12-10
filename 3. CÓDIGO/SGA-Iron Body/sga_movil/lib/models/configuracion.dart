class Configuracion {
  const Configuracion({
    this.capacidadMax = 180,
    this.umbralModerado = 60,
    this.umbralAlerta = 80,
    this.umbralLleno = 100,
    this.graciaClaseMin = 30,
    this.salidaInferidaHoras = 3,
  });
  final int capacidadMax, graciaClaseMin;
  final num umbralModerado, umbralAlerta, umbralLleno, salidaInferidaHoras;
  int get inferenciaMs =>
      (salidaInferidaHoras * Duration.millisecondsPerHour).round();
  factory Configuracion.desde(Map<String, dynamic> m) => Configuracion(
    capacidadMax: m['capacidadMax'],
    umbralModerado: m['umbralModerado'],
    umbralAlerta: m['umbralAlerta'],
    umbralLleno: m['umbralLleno'],
    graciaClaseMin: m['graciaClaseMin'],
    salidaInferidaHoras: m['salidaInferidaHoras'],
  );
}
