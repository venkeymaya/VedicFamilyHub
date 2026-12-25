import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/repo.dart';

@pragma('vm:entry-point')
Future<void> _bgHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(_bgHandler);
  runApp(const VedicFamilyHubApp());
}

class VedicFamilyHubApp extends StatelessWidget {
  const VedicFamilyHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider(create: (_) => Repo()),
        ChangeNotifierProvider(create: (_) => ThemeController()),
      ],
      child: Builder(
        builder: (context) {
          final themeCtrl = context.watch<ThemeController>();
          return MaterialApp(
            title: 'Vedic Family Hub',
            debugShowCheckedModeBanner: false,
            theme: buildLightTheme(),
            darkTheme: buildTheme(),
            themeMode: themeCtrl.value,
            home: StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (_, s) => AuthGate(user: s.data),
            ),
          );
        },
      ),
    );
  }
}
