import 'package:flutter/services.dart';

import 'google_nonce_flow.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/onboarding_data.dart';

/// Supabase is enabled only when both local build-time settings are provided.
class MilexAuth {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
  );
  static bool get configured => url.isNotEmpty && key.isNotEmpty;
  static String? currentRole;
  static bool _googleBusy = false;
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    if (url.isEmpty != key.isEmpty) {
      throw StateError('Supply both SUPABASE_URL and SUPABASE_ANON_KEY.');
    }
    if (configured) {
      await Supabase.initialize(url: url, publishableKey: key);
      if (client.auth.currentSession != null) {
        try {
          await accountType();
        } catch (_) {
          currentRole = null;
        }
      }
    }
  }

  static Future<AuthResponse> register({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String country,
  }) => client.auth.signUp(
    email: email,
    password: password,
    data: {'full_name': name, 'phone_number': phone, 'country': country},
  );

  static Future<AuthResponse> login(String email, String password) =>
      client.auth.signInWithPassword(email: email, password: password);

  static Future<AuthResponse> signInWithGoogle() async {
    if (!configured || googleWebClientId.isEmpty) {
      throw const GoogleLoginFailure(
        'Google Sign-In is not configured for this build.',
      );
    }
    if (_googleBusy) {
      throw const GoogleLoginFailure('Google sign-in is already in progress.');
    }
    _googleBusy = true;
    try {
      AuthResponse? response;
      final flow = GoogleNonceFlow(
        requestToken: (hashed) =>
            AndroidGoogleCredentials.request(googleWebClientId, hashed),
        exchange: (token, raw) async {
          response = await client.auth.signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: token,
            nonce: raw,
          );
        },
      );
      await flow.run();
      return response!;
    } on PlatformException catch (error) {
      if (error.code == 'canceled') {
        throw const GoogleLoginFailure('Google sign-in was canceled.');
      }
      throw const GoogleLoginFailure(
        'Google Sign-In could not finish. Check your connection and OAuth configuration.',
      );
    } on AuthRetryableFetchException {
      throw const GoogleLoginFailure(
        'Could not connect to Supabase. Check your connection and try again.',
      );
    } on AuthException {
      throw const GoogleLoginFailure(
        'Google credentials could not be accepted. Check OAuth settings and try again.',
      );
    } on StateError catch (error) {
      throw GoogleLoginFailure(error.message);
    } on UnsupportedError {
      throw const GoogleLoginFailure(
        'Google Sign-In is currently supported on Android only.',
      );
    } finally {
      _googleBusy = false;
    }
  }

  static Future<void> signOutGoogle() async {
    try {
      await AndroidGoogleCredentials.clear();
    } catch (_) {
      // Supabase has already cleared its session.
    }
  }

  static Future<String> accountType() async {
    final role = (await client.rpc('current_account_type')) as String;
    if (role != 'owner' && role != 'renter') {
      throw StateError('Unknown account type.');
    }
    currentRole = role;
    return role;
  }

  static OnboardingData sessionDraft() {
    final user = client.auth.currentUser;
    final metadata = user?.userMetadata ?? const <String, dynamic>{};
    return OnboardingData(
      userId: user?.id,
      fullName: metadata['full_name'] as String? ?? '',
      phoneNumber: metadata['phone_number'] as String? ?? '',
      country: metadata['country'] as String?,
    );
  }
}

class GoogleLoginFailure implements Exception {
  const GoogleLoginFailure(this.message);
  final String message;
}
