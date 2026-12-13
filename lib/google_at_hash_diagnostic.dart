import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth/google_nonce_flow.dart';

/// Diagnostic only: this parses an untrusted token solely to report whether
/// a claim exists. It never authenticates a user or sends the token elsewhere.
bool hasAtHashClaim(String token) {
  final parts = token.split('.');
  if (parts.length != 3) throw const FormatException('Invalid token');
  final data = jsonDecode(
    utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
  );
  if (data is! Map) throw const FormatException('Invalid token');
  return data.containsKey('at_hash');
}

void main() => runApp(const GoogleAtHashDiagnostic());

class GoogleAtHashDiagnostic extends StatefulWidget {
  const GoogleAtHashDiagnostic({super.key});
  @override
  State<GoogleAtHashDiagnostic> createState() => _GoogleAtHashDiagnosticState();
}

class _GoogleAtHashDiagnosticState extends State<GoogleAtHashDiagnostic> {
  static const _clientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  bool _busy = false;
  String? _result;

  Future<void> _inspect() async {
    if (_busy) return;
    if (_clientId.isEmpty) {
      setState(() => _result = 'Google client ID is missing.');
      return;
    }
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final random = Random.secure();
      final rawNonce = base64UrlEncode(
        List<int>.generate(32, (_) => random.nextInt(256)),
      ).replaceAll('=', '');
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
      final token = await AndroidGoogleCredentials.request(
        _clientId,
        hashedNonce,
      );
      if (token == null || token.isEmpty) {
        throw const FormatException('Missing token');
      }
      final present = hasAtHashClaim(token);
      if (mounted) {
        setState(
          () => _result = present ? 'at_hash: present' : 'at_hash: absent',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _result = error.code == 'canceled'
              ? 'Sign-in cancelled.'
              : 'Google sign-in failed.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => _result = 'Diagnostic could not complete.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: const Text('Google token diagnostic')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: _busy ? null : _inspect,
              child: const Text('Check at_hash'),
            ),
            if (_result != null) Text(_result!),
          ],
        ),
      ),
    ),
  );
}
