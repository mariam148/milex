import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One independently generated nonce per attempt, including retries.
class GoogleNonceFlow {
  GoogleNonceFlow({required this.requestToken, required this.exchange});
  final Future<String?> Function(String hashedNonce) requestToken;
  final Future<void> Function(String idToken, String rawNonce) exchange;
  bool _busy = false;

  Future<void> run() async {
    if (_busy) throw StateError('Google sign-in is already in progress.');
    _busy = true;
    try {
      final random = Random.secure();
      final raw = base64UrlEncode(
        List<int>.generate(32, (_) => random.nextInt(256)),
      ).replaceAll('=', '');
      final hashed = sha256.convert(utf8.encode(raw)).toString();
      final token = await requestToken(hashed);
      if (token == null || token.isEmpty) {
        throw StateError('Google did not return an ID token.');
      }
      // Credential Manager provides only an ID token. Fail closed if Google
      // issues a token requiring a matching access token to be checked.
      final parts = token.split('.');
      if (parts.length != 3) {
        throw StateError('Google returned an invalid ID token.');
      }
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map || payload['at_hash'] != null) {
        throw StateError(
          'Google returned an ID token requiring an access token.',
        );
      }
      await exchange(token, raw);
    } finally {
      _busy = false;
    }
  }
}

class AndroidGoogleCredentials {
  static const _channel = MethodChannel('milex/google_credentials');
  static Future<String?> request(String clientId, String hashedNonce) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError(
        'Google sign-in is currently supported on Android only.',
      );
    }
    return _channel.invokeMethod<String>('signIn', {
      'clientId': clientId,
      'nonce': hashedNonce,
    });
  }

  static Future<void> clear() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await _channel.invokeMethod<void>('signOut');
    }
  }
}
