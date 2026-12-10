import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/presencia.dart';
import '../viewmodels/sga_viewmodel.dart';
import 'pantalla_consentimiento_app.dart';

class ModalSimulacionBLE extends StatefulWidget {
  const ModalSimulacionBLE({super.key});

  @override
  State<ModalSimulacionBLE> createState() => _ModalSimulacionBLEState();
}

class _ModalSimulacionBLEState extends State<ModalSimulacionBLE> {
  double rssi = -65;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SgaViewModel>();
    final permite =
        vm.conectado && vm.consentimiento?.otorgado == true && !vm.ocupado;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Simulación BLE',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (vm.local)
                DropdownButtonFormField<SocioDemo>(
                  key: ValueKey(vm.socio),
                  initialValue: vm.socio,
                  decoration: const InputDecoration(
                    labelText: 'Cliente simulado',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final socio in SocioDemo.values)
                      DropdownMenuItem(value: socio, child: Text(socio.nombre)),
                  ],
                  onChanged: vm.ocupado
                      ? null
                      : (socio) {
                          if (socio != null) vm.seleccionar(socio);
                        },
                ),
              if (vm.conectado) ...[
                const SizedBox(height: 16),
                const PantallaConsentimientoApp(enModal: true),
                const Divider(height: 30),
                Text('RSSI  ${rssi.round()} dBm'),
                Slider(
                  value: rssi,
                  min: -90,
                  max: -40,
                  divisions: 50,
                  label: '${rssi.round()} dBm',
                  semanticFormatterCallback: (v) => '${v.round()} dBm',
                  onChanged: permite
                      ? (valor) => setState(() => rssi = valor)
                      : null,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: permite
                          ? () => vm.emitir(Puerta.entrada, rssi.round())
                          : null,
                      icon: const Icon(Icons.login),
                      label: const Text('Beacon 1 · Entrada'),
                    ),
                    OutlinedButton.icon(
                      onPressed: permite
                          ? () => vm.emitir(Puerta.salida, rssi.round())
                          : null,
                      icon: const Icon(Icons.logout),
                      label: const Text('Beacon 2 · Salida'),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Modo Offline'),
                  value: vm.offlineDemo,
                  onChanged: vm.ocupado ? null : vm.modoOffline,
                ),
                TextButton.icon(
                  onPressed: permite && !vm.offlineDemo
                      ? vm.simularPermanencia
                      : null,
                  icon: const Icon(Icons.timelapse),
                  label: const Text('Simular permanencia > 3 horas'),
                ),
              ],
              if (vm.ocupado) const LinearProgressIndicator(),
              if (vm.aviso != null || vm.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      vm.error ?? vm.aviso!,
                      style: TextStyle(
                        color: vm.error == null
                            ? null
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
