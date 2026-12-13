import 'package:flutter/material.dart';

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/sign_up_screen.dart';
import 'auth/supabase_auth_service.dart';
import 'auth/auth_navigation.dart';
import 'screens/login_screen.dart';
import 'screens/connected_recovery_screen.dart';
import 'screens/account_gate_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MilexAuth.initialize();
  runApp(const MileXApp());
}

class MileXApp extends StatefulWidget {
  const MileXApp({super.key});

  @override
  State<MileXApp> createState() => _MileXAppState();
}

class _MileXAppState extends State<MileXApp> {
  final _navigator = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    if (MilexAuth.configured) {
      _authSubscription = MilexAuth.client.auth.onAuthStateChange.listen((
        state,
      ) {
        if (state.event == AuthChangeEvent.signedOut) {
          MilexAuth.currentRole = null;
          DemoNavigation.clearSession();
          _navigator.currentState?.pushAndRemoveUntil(
            MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
            (_) => false,
          );
        } else if (state.event == AuthChangeEvent.passwordRecovery) {
          _navigator.currentState?.pushAndRemoveUntil(
            MaterialPageRoute<void>(
              builder: (_) => const ConnectedNewPasswordScreen(),
            ),
            (_) => false,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      title: 'MileX',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF050519),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6036FF),
          brightness: Brightness.dark,
        ),
      ),
      home: MilexAuth.configured && MilexAuth.client.auth.currentSession != null
          ? const AccountGateScreen()
          : MilexAuth.configured
          ? const LoginScreen()
          : const SignUpScreen(),
    );
  }
}
