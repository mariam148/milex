import 'package:flutter_test/flutter_test.dart';
import 'package:milex/repositories/booking_repository.dart';
import 'package:milex/models/booking_model.dart';

void main() {
  test('Request keys are distinct RFC4122 version 4 UUIDs', () {
    final keys = List.generate(100, (_) => BookingRepository.requestKey());
    expect(keys.toSet().length, 100);
    for (final key in keys) {
      expect(
        key,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
    }
  });
  test('Server booking restores quote and cancellation status', () {
    final booking = BookingRepository.fromRow({
      'id': 'id',
      'reference': 'MILEX-test',
      'car_id': 'car',
      'car_name_snapshot': 'Nissan Sentra',
      'car_image_asset_snapshot': null,
      'created_at': '2026-12-01T00:00:00Z',
      'pickup_at': '2030-01-01T10:00:00Z',
      'return_at': '2030-01-04T10:00:00Z',
      'pickup_location': 'Cairo',
      'dropoff_location': 'Cairo',
      'status': 'cancelled',
      'booking_quotes': {
        'daily_price_minor': 5500,
        'total_minor': 18645,
        'currency': 'USD',
      },
    });
    expect(booking.details.totalCents, 18645);
    expect(booking.totalMinor, 18645);
    expect(booking.statusAt(DateTime(2027)), DemoBookingStatus.past);
  });
}
