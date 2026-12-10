import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/consentimiento.dart';
import '../viewmodels/sga_viewmodel.dart';

class PantallaConsentimientoApp extends StatelessWidget {
  const PantallaConsentimientoApp({super.key, this.enModal = false});
  final bool enModal;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SgaViewModel>();
    final otorgado = vm.consentimiento?.otorgado == true;
    final estado = vm.consentimiento?.estado.valor ?? 'Pendiente';
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.shield_outlined,
          color: Theme.of(context).colorScheme.primary,
          size: 32,
        ),
        const SizedBox(height: 10),
        Text(
          'Consentimiento BLE · $estado',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        const Text(
          'Con tu autorización, Iron Body registra la hora de entrada y salida por Bluetooth y consulta tu reserva de clase para calcular el aforo de musculación. Puedes retirar la autorización cuando quieras y seguir consultando el aforo.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            if (!otorgado)
              FilledButton(
                onPressed: vm.ocupado || vm.offlineDemo
                    ? null
                    : () => vm.decidir(EstadoConsentimiento.otorgado),
                child: const Text('Otorgar'),
              ),
            if (otorgado)
              OutlinedButton(
                onPressed: vm.ocupado
                    ? null
                    : () => vm.decidir(EstadoConsentimiento.revocado),
                child: const Text('Revocar'),
              )
            else if (vm.consentimiento?.estado !=
                EstadoConsentimiento.rechazado)
              OutlinedButton(
                onPressed: vm.ocupado
                    ? null
                    : () => vm.decidir(EstadoConsentimiento.rechazado),
                child: const Text('Rechazar'),
              ),
          ],
        ),
      ],
    );
    if (enModal) return contenido;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacidad')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: Padding(padding: const EdgeInsets.all(20), child: contenido),
          ),
          if (vm.aviso != null) Text(vm.aviso!),
          if (vm.error != null)
            Text(
              vm.error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }
}
