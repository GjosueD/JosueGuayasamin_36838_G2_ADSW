import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

const modoLocalSGA = bool.fromEnvironment('SGA_LOCAL', defaultValue: true);

Future<FirebaseAuth> iniciarFirebaseSGA() async {
  const proyecto = String.fromEnvironment('SGA_PROJECT_ID');
  const apiKey = String.fromEnvironment('SGA_API_KEY');
  const appId = String.fromEnvironment('SGA_APP_ID');
  const sender = String.fromEnvironment('SGA_SENDER_ID');
  if (!modoLocalSGA &&
      [proyecto, apiKey, appId, sender].any((v) => v.isEmpty)) {
    throw StateError(
      'Configura SGA_PROJECT_ID, SGA_API_KEY, SGA_APP_ID y SGA_SENDER_ID.',
    );
  }
  await Firebase.initializeApp(
    options: modoLocalSGA
        ? const FirebaseOptions(
            apiKey: 'demo-api-key',
            appId: '1:123456789:web:1234567890abcdef',
            messagingSenderId: '123456789',
            projectId: 'demo-ironbody',
          )
        : const FirebaseOptions(
            apiKey: apiKey,
            appId: appId,
            messagingSenderId: sender,
            projectId: proyecto,
            authDomain: String.fromEnvironment('SGA_AUTH_DOMAIN'),
          ),
  );
  final auth = FirebaseAuth.instance;
  if (modoLocalSGA) {
    const host = String.fromEnvironment(
      'SGA_EMULATOR_HOST',
      defaultValue: 'localhost',
    );
    await auth.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }
  return auth;
}
