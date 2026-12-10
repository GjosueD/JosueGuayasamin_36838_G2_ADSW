import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sga_movil/models/aforo.dart';
import 'package:sga_movil/models/configuracion.dart';
import 'package:sga_movil/views/pantalla_aforo_app.dart';
import 'package:sga_movil/views/tema_iron_body.dart';

void main() {
  testWidgets('El aforo muestra estado, porcentaje y conteo', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: temaIronBody(),
        home: const Scaffold(
          body: MedidorAforo(aforo: Aforo(120, Configuracion(), null)),
        ),
      ),
    );
    expect(find.text('Moderado'), findsOneWidget);
    expect(find.text('67 %'), findsOneWidget);
    expect(find.text('120/180 personas'), findsOneWidget);
  });
}
