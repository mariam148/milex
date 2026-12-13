import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../services/demo_session.dart';
import '../widgets/demo_widgets.dart';
import 'booking_confirmed_screen.dart';
import '../auth/supabase_auth_service.dart';

class SecurePaymentScreen extends StatefulWidget {
  const SecurePaymentScreen({
    super.key,
    required this.draft,
    required this.session,
  });
  final BookingDraft draft;
  final DemoSession session;
  @override
  State<SecurePaymentScreen> createState() => _SecurePaymentScreenState();
}

class _SecurePaymentScreenState extends State<SecurePaymentScreen> {
  bool _agree = false, _confirming = false;
  final _confirmationKey = Object();
  Future<void> _confirm() async {
    if (!_agree || _confirming) return;
    setState(() => _confirming = true);
    try {
      final booking = await widget.session.bookings.submit(
        widget.draft,
        _confirmationKey,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) =>
              BookingConfirmedScreen(booking: booking, session: widget.session),
        ),
        (route) => route.isFirst,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _confirming = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Booking could not be saved. Check your connection, dates and current price, then retry.',
            ),
          ),
        );
      }
    }
  }

  Widget _dummy(String label, String value, {bool obscure = false}) =>
      TextField(
        readOnly: true,
        enabled: false,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          hintText: value,
          border: const OutlineInputBorder(),
        ),
      );
  @override
  Widget build(BuildContext context) => DemoPage(
    title: 'Secure Payment',
    footer: DemoAction(
      _confirming
          ? 'Submitting…'
          : MilexAuth.configured
          ? 'Submit booking request'
          : 'Pay Securely (Demo)',
      onPressed: _agree && !_confirming ? _confirm : null,
    ),
    children: [
      const DemoNotice(
        'Demo payment - no money will be charged. Do not enter real card information. All fields below are non-editable dummy labels.',
      ),
      DemoPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.credit_card, color: demoPurple, size: 44),
            Text(
              widget.draft.paymentMethod,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _dummy('Cardholder name', 'MILEX DEMO USER'),
            const SizedBox(height: 12),
            _dummy('Card number', 'DEMO / NOT A REAL CARD'),
            const SizedBox(height: 12),
            _dummy('Expiration date', 'MM / YY (dummy)'),
            const SizedBox(height: 12),
            _dummy('CVV', 'Not collected'),
          ],
        ),
      ),
      Text(
        widget.draft.car.name,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      DemoPriceBreakdown(widget.draft),
      Material(
        color: Colors.transparent,
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          key: const ValueKey('demo-payment-consent'),
          value: _agree,
          title: Text(
            MilexAuth.configured
                ? 'I agree to submit this booking request. Payment is simulated; Owner approval is required.'
                : 'I understand this creates only a local demo booking.',
          ),
          onChanged: _confirming
              ? null
              : (value) => setState(() => _agree = value ?? false),
        ),
      ),
    ],
  );
}
