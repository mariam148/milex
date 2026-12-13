import 'package:flutter/material.dart';

import '../auth/supabase_auth_service.dart';
import '../widgets/demo_widgets.dart';
import 'home_screen.dart';
import 'owner_home_screen.dart';
import 'profile_photo_screen.dart';
import 'drivers_license_screen.dart';
import 'current_address_screen.dart';
import '../models/onboarding_data.dart';
import '../services/onboarding_store.dart';

class AccountGateScreen extends StatefulWidget {
  const AccountGateScreen({super.key});
  @override
  State<AccountGateScreen> createState() => _AccountGateScreenState();
}

class _AccountGateScreenState extends State<AccountGateScreen> {
  late Future<({String role, String step, OnboardingData data})> _account =
      _load();
  Future<({String role, String step, OnboardingData data})> _load() async {
    final role = await MilexAuth.accountType();
    if (role == 'owner') {
      return (role: role, step: 'complete', data: MilexAuth.sessionDraft());
    }
    final draft = await OnboardingStore.load();
    return (role: role, step: draft.step, data: draft.data);
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<({String role, String step, OnboardingData data})>(
    future: _account,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return DemoPage(
          title: 'Connection error',
          children: [
            const Text(
              'Could not load your account. Check the Supabase connection.',
            ),
            DemoAction(
              'Try again',
              onPressed: () => setState(() => _account = _load()),
            ),
          ],
        );
      }
      if (!snapshot.hasData) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final account = snapshot.data!;
      return onboardingDestination(account.role, account.step, account.data);
    },
  );
}

Widget onboardingDestination(String role, String step, OnboardingData data) {
  if (role == 'owner') return OwnerHomeScreen(data: data);
  return switch (step) {
    'photo' => ProfilePhotoScreen(data: data),
    'license' => DriversLicenseScreen(data: data),
    'address' => CurrentAddressScreen(data: data),
    'complete' => HomeScreen(onboardingData: data),
    _ => throw StateError('Unknown onboarding step.'),
  };
}
