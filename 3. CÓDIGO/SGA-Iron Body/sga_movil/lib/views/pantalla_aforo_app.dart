import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/aforo.dart';
import '../viewmodels/sga_viewmodel.dart';
import 'historial_aforo.dart';
import 'modal_simulacion_ble.dart';
import 'pantalla_consentimiento_app.dart';
import 'tema_iron_body.dart';

class PantallaAforoApp extends StatelessWidget {
  const PantallaAforoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SgaViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: const MarcaIronBody(),
        actions: [
          if (vm.conectado)
            IconButton(
              tooltip: 'Privacidad',
              icon: const Icon(Icons.shield_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const PantallaConsentimientoApp(),
                ),
              ),
            ),
          if (vm.conectado && !vm.local)
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: vm.ocupado ? null : vm.salir,
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Aforo de musculación',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (vm.conectado) Text(vm.nombre),
              const SizedBox(height: 20),
              if (vm.aforo case final aforo?)
                MedidorAforo(aforo: aforo)
              else if (vm.conectado)
                const LinearProgressIndicator(semanticsLabel: 'Cargando aforo')
              else if (vm.local)
                const Text(
                  'Elige un socio de prueba para consultar el aforo y simular las puertas.',
                )
              else
                const _Ingreso(),
              if (vm.local || vm.conectado) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .92,
                      maxWidth: 620,
                    ),
                    builder: (_) => const ModalSimulacionBLE(),
                  ),
                  icon: const Icon(Icons.bluetooth_searching),
                  label: const Text('Modo Demo BLE'),
                ),
              ],
              if (vm.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    vm.error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (vm.conectado) ...[
                const SizedBox(height: 28),
                HistorialAforo(
                  muestras: vm.historial,
                  capacidad: vm.aforo?.configuracion.capacidadMax ?? 180,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MedidorAforo extends StatelessWidget {
  const MedidorAforo({super.key, required this.aforo});
  final Aforo aforo;
  @override
  Widget build(BuildContext context) {
    final (estado, color) = switch (aforo.semaforo) {
      Semaforo.libre => ('Libre', const Color(0xff1fc77d)),
      Semaforo.moderado => ('Moderado', const Color(0xfff0bd16)),
      Semaforo.lleno => ('Lleno', const Color(0xffe5383b)),
    };
    final porcentaje = '${aforo.porcentaje.round()} %';
    final ultima = aforo.actualizadoEn?.toUtc().subtract(
      const Duration(hours: 5),
    );
    final hora = ultima == null
        ? null
        : '${ultima.hour.toString().padLeft(2, '0')}:${ultima.minute.toString().padLeft(2, '0')}';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 16, color: color),
                const SizedBox(width: 8),
                Text(estado, style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox.square(
              dimension: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: (aforo.porcentaje / 100).clamp(0, 1).toDouble(),
                    strokeWidth: 11,
                    color: color,
                    backgroundColor: color.withValues(alpha: .14),
                    semanticsLabel: 'Ocupación',
                    semanticsValue: porcentaje,
                  ),
                  Center(
                    child: Text(
                      porcentaje,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              '${aforo.cantidad}/${aforo.configuracion.capacidadMax} personas',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (hora != null) Text('Actualizado a las $hora · Guayaquil'),
          ],
        ),
      ),
    );
  }
}

class _Ingreso extends StatefulWidget {
  const _Ingreso();
  @override
  State<_Ingreso> createState() => _IngresoState();
}

class _IngresoState extends State<_Ingreso> {
  final correo = TextEditingController();
  final clave = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    correo.dispose();
    clave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SgaViewModel>();
    return Form(
      key: form,
      child: Column(
        children: [
          TextFormField(
            controller: correo,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Correo'),
            validator: (v) => v!.contains('@') ? null : 'Ingresa tu correo',
          ),
          TextFormField(
            controller: clave,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Contraseña'),
            validator: (v) => v!.isEmpty ? 'Ingresa la contraseña' : null,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: vm.ocupado
                ? null
                : () {
                    if (form.currentState!.validate()) {
                      vm.entrar(correo.text, clave.text);
                    }
                  },
            child: const Text('Entrar'),
          ),
        ],
      ),
    );
  }
}
