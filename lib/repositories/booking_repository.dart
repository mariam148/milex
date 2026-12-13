import 'package:flutter/foundation.dart';

import 'dart:math';

import '../models/booking_model.dart';
import '../models/car_model.dart';
import '../auth/supabase_auth_service.dart';

class BookingRepository extends ChangeNotifier {
  bool loading = false;
  String? error;
  final Map<Object, String> _requestKeys = {};
  static String requestKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  static BookingModel fromRow(Map<String, dynamic> row) {
    final quote = row['booking_quotes'] as Map<String, dynamic>;
    final car = CarModel(
      id: row['car_id'] as String,
      brand: row['car_name_snapshot'] as String,
      model: '',
      year: 0,
      category: 'Rental',
      showYear: false,
      imageAssetPath: row['car_image_asset_snapshot'] as String?,
      dailyRentalPrice: (quote['daily_price_minor'] as num).toDouble() / 100,
      currency: quote['currency'] as String,
    );
    return BookingModel(
      id: row['id'] as String,
      reference: row['reference'] as String,
      createdAt: DateTime.parse(row['created_at'] as String),
      serverStatus: row['status'] as String,
      totalMinor: (quote['total_minor'] as num).toInt(),
      draft: BookingDraft(
        car: car,
        pickup: DateTime.parse(row['pickup_at'] as String).toLocal(),
        returnAt: DateTime.parse(row['return_at'] as String).toLocal(),
        pickupLocation: row['pickup_location'] as String,
        dropoffLocation: row['dropoff_location'] as String,
        paymentMethod: 'Simulated payment',
      ),
    );
  }

  static const selection = '*, booking_quotes!booking_current_quote_fk(*)';
  Future<void> load() async {
    if (!MilexAuth.configured || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final rows = await MilexAuth.client
          .from('bookings')
          .select(selection)
          .order('created_at');
      _bookings
        ..clear()
        ..addAll(rows.map(fromRow));
    } catch (_) {
      error = 'Could not load bookings. Please retry.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<BookingModel> submit(BookingDraft draft, Object key) async {
    if (!MilexAuth.configured) return confirm(draft, key);
    if (_confirmed.containsKey(key)) return _confirmed[key]!;
    final id = await MilexAuth.client.rpc(
      'create_booking',
      params: {
        'p_car': draft.car.id,
        'p_request_key': _requestKeys.putIfAbsent(key, requestKey),
        'p_pickup': draft.pickup.toUtc().toIso8601String(),
        'p_return': draft.returnAt.toUtc().toIso8601String(),
        'p_pickup_tz': 'UTC',
        'p_return_tz': 'UTC',
        'p_pickup_location': draft.pickupLocation.trim(),
        'p_dropoff_location': draft.dropoffLocation.trim(),
        'p_daily': draft.dailyCents,
        'p_currency': draft.car.currency,
      },
    );
    final row = await MilexAuth.client
        .from('bookings')
        .select(selection)
        .eq('id', id as String)
        .single();
    final booking = fromRow(row);
    _confirmed[key] = booking;
    _bookings.removeWhere((b) => b.id == booking.id);
    _bookings.add(booking);
    notifyListeners();
    return booking;
  }

  Future<void> transition(BookingModel booking, String status) async {
    await MilexAuth.client.rpc(
      'transition_booking',
      params: {'p_booking': booking.id, 'p_status': status},
    );
    await load();
    if (error != null) throw StateError(error!);
  }

  final List<BookingModel> _bookings = [];
  final Map<Object, BookingModel> _confirmed = {};
  static int _sequence = 0;
  List<BookingModel> get bookings => List.unmodifiable(_bookings.reversed);

  /// Idempotent for a single payment preview, including repeated button taps.
  BookingModel confirm(BookingDraft draft, Object confirmationKey) {
    final existing = _confirmed[confirmationKey];
    if (existing != null) return existing;
    if (!draft.valid ||
        draft.pickupLocation.trim().isEmpty ||
        draft.dropoffLocation.trim().isEmpty) {
      throw ArgumentError(
        'Valid rental dates and demo locations are required.',
      );
    }
    final now = DateTime.now();
    final booking = BookingModel(
      reference: 'DEMO-${now.microsecondsSinceEpoch}-${++_sequence}',
      draft: draft,
      createdAt: now,
    );
    _confirmed[confirmationKey] = booking;
    _bookings.add(booking);
    notifyListeners();
    return booking;
  }

  List<BookingModel> forStatus(DemoBookingStatus status, DateTime now) =>
      bookings.where((booking) => booking.statusAt(now) == status).toList();
  void clear() {
    _bookings.clear();
    _confirmed.clear();
    _requestKeys.clear();
    notifyListeners();
  }
}
