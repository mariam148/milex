import 'package:flutter/material.dart';

import '../models/onboarding_data.dart';
import '../repositories/car_repository.dart';
import '../services/demo_session.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/owner_home_screen.dart';
import 'supabase_auth_service.dart';

/// Local UI navigation only. No account, credentials or authenticated session.
class DemoNavigation {
  static OnboardingData? _draft;
  static DemoSession? _session;
  static void rememberDraft(OnboardingData data) {
    _draft = data;
  }

  static void useSession(DemoSession session) {
    _session = session;
    _draft = session.profile;
  }

  static void clearSession() {
    _session?.clear();
    _session = null;
    _draft = null;
  }

  static Future<void> openHome(
    BuildContext context, {
    OnboardingData? data,
  }) async {
    final session = _session ??= DemoSession.forCars(CarRepository());
    session.profile = data ?? _draft ?? session.profile;
    rememberDraft(session.profile);
    await Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => MilexAuth.configured && MilexAuth.currentRole == 'owner'
            ? OwnerHomeScreen(data: session.profile)
            : HomeScreen(
                onboardingData: session.profile,
                repository: session.cars,
              ),
      ),
      (_) => false,
    );
  }

  static Future<void> logout(BuildContext context, DemoSession session) async {
    if (MilexAuth.configured) {
      try {
        await MilexAuth.client.auth.signOut();
        await MilexAuth.signOutGoogle();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not sign out. Please try again.'),
            ),
          );
        }
        return;
      }
    }
    MilexAuth.currentRole = null;
    clearSession();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }
}
