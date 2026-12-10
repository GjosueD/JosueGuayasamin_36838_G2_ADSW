import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'firebase_sga.dart';
import 'viewmodels/sga_viewmodel.dart';
import 'views/pantalla_aforo_app.dart';
import 'views/tema_iron_body.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final auth = await iniciarFirebaseSGA();
    runApp(
      ChangeNotifierProvider(
        create: (_) => SgaViewModel(auth, local: modoLocalSGA),
        child: const IronBodyApp(),
      ),
    );
  } catch (e) {
    runApp(
      IronBodyApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('No se pudo iniciar Iron Body. $e'),
            ),
          ),
        ),
      ),
    );
  }
}

class IronBodyApp extends StatelessWidget {
  const IronBodyApp({super.key, this.home});
  final Widget? home;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Iron Body Gym',
    debugShowCheckedModeBanner: false,
    theme: temaIronBody(),
    home: home ?? const PantallaAforoApp(),
  );
}
