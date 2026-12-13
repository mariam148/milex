import 'package:flutter/material.dart';

import '../models/booking_model.dart';
import '../services/demo_session.dart';
import '../widgets/demo_widgets.dart';
import 'car_health_screen.dart';

class BookingDetailsScreen extends StatelessWidget {
  const BookingDetailsScreen({
    super.key,
    required this.booking,
    required this.session,
  });
  final BookingModel booking;
  final DemoSession session;
  @override
  Widget build(BuildContext context) {
    final draft = booking.details;
    return DemoPage(
      title: 'Booking Details',
      children: [
        DemoNotice(
          booking.id == null
              ? 'Local demo booking. No external transaction or reservation.'
              : 'Saved booking request. Payment, GPS and vehicle diagnostics are simulated.',
        ),
        DemoVehicle(draft.car),
        Text(booking.reference),
        Text(
          'Status: ${booking.serverStatus ?? '${booking.statusAt(DateTime.now()).name} (demo)'}',
        ),
        Text(
          'Pickup: ${demoDate(draft.pickup)}\nReturn: ${demoDate(draft.returnAt)}\nFrom: ${draft.pickupLocation}\nTo: ${draft.dropoffLocation}',
          style: const TextStyle(height: 1.8),
        ),
        DemoPriceBreakdown(draft),
        DemoAction(
          'Car Health',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CarHealthScreen(car: draft.car, session: session),
            ),
          ),
        ),
      ],
    );
  }
}
