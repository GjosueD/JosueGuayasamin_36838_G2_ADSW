enum EstadoConsentimiento {
  otorgado('Otorgado'),
  rechazado('Rechazado'),
  revocado('Revocado');

  const EstadoConsentimiento(this.valor);
  final String valor;
}

class Consentimiento {
  const Consentimiento(this.estado, this.fechaMs, this.decisionId);
  final EstadoConsentimiento estado;
  final int fechaMs;
  final String decisionId;
  bool get otorgado => estado == EstadoConsentimiento.otorgado;
  Map<String, dynamic> toMap() => {
    'estado': estado.valor,
    'fechaMs': fechaMs,
    'decisionId': decisionId,
  };
  factory Consentimiento.desde(Map<String, dynamic> m) => Consentimiento(
    EstadoConsentimiento.values.firstWhere((e) => e.valor == m['estado']),
    m['fechaMs'],
    m['decisionId'],
  );
}
