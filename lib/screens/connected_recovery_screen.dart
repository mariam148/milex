import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/supabase_auth_service.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/demo_widgets.dart';
import 'login_screen.dart';

class ConnectedRecoveryScreen extends StatefulWidget {
  const ConnectedRecoveryScreen({super.key, this.initialEmail = ''});
  final String initialEmail;
  @override
  State<ConnectedRecoveryScreen> createState() =>
      _ConnectedRecoveryScreenState();
}

class _ConnectedRecoveryScreenState extends State<ConnectedRecoveryScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _busy = false;
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid email.')));
      return;
    }
    setState(() => _busy = true);
    try {
      await MilexAuth.client.auth.resetPasswordForEmail(
        email,
        redirectTo: 'io.milex.app://reset-password',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'If an account exists, check your email for a recovery link.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not request recovery. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    title: 'Forgot Password',
    children: [
      const Text(
        'Enter your account email to receive a password recovery link.',
      ),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: authDecoration('Email'),
      ),
      DemoAction(
        _busy ? 'Sending…' : 'Send recovery link',
        onPressed: _busy ? null : _send,
      ),
    ],
  );
}

class ConnectedNewPasswordScreen extends StatefulWidget {
  const ConnectedNewPasswordScreen({super.key});
  @override
  State<ConnectedNewPasswordScreen> createState() =>
      _ConnectedNewPasswordScreenState();
}

class _ConnectedNewPasswordScreenState
    extends State<ConnectedNewPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _password.text;
    if (password.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'[0-9]').hasMatch(password) ||
        password != _confirm.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Passwords must match and contain at least 8 characters, uppercase, lowercase and a number.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await MilexAuth.client.auth.updateUser(
        UserAttributes(password: password),
      );
      await MilexAuth.client.auth.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not reset password. Request a new link and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    title: 'Create new password',
    children: [
      TextField(
        controller: _password,
        obscureText: true,
        decoration: authDecoration('New password'),
      ),
      TextField(
        controller: _confirm,
        obscureText: true,
        decoration: authDecoration('Confirm password'),
      ),
      DemoAction(
        _busy ? 'Saving…' : 'Reset password',
        onPressed: _busy ? null : _save,
      ),
    ],
  );
}
