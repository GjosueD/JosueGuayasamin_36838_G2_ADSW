import 'package:flutter/material.dart';

import '../models/aforo.dart';
import 'tema_iron_body.dart';

class HistorialAforo extends StatelessWidget {
  const HistorialAforo({
    super.key,
    required this.muestras,
    required this.capacidad,
  });
  final List<MuestraFranja> muestras;
  final int capacidad;

  @override
  Widget build(BuildContext context) {
    final recientes = muestras.reversed.take(7).toList().reversed;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Historial por hora',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (muestras.isEmpty)
              const Text('Las franjas aparecen al registrar cambios de aforo.')
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final muestra in recientes)
                    Expanded(
                      child: Tooltip(
                        message:
                            '${muestra.franja.replaceAll('_', ' · ')}:00, ${muestra.cantidad} personas',
                        child: Column(
                          children: [
                            Text('${muestra.cantidad}'),
                            const SizedBox(height: 4),
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              height:
                                  4 +
                                  80 *
                                      (muestra.cantidad / capacidad).clamp(
                                        0,
                                        1,
                                      ),
                              decoration: const BoxDecoration(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [oroIron, Color(0xffffa018)],
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${muestra.franja.split('_').last}:00',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
