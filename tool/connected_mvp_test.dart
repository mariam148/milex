// Explicit live local test: flutter test --no-pub --dart-define-from-file=.dart_tool/mvp-local.json tool/connected_mvp_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:milex/auth/supabase_auth_service.dart';
import 'package:milex/models/booking_model.dart';
import 'package:milex/repositories/car_repository.dart';
import 'package:milex/repositories/booking_repository.dart';
import 'package:milex/services/onboarding_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // This explicitly invoked integration test uses the real local HTTP stack.
  HttpOverrides.global = null;
  test('Live local renter: login, onboarding restoration, catalog, favorites, booking, cancellation and logout', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final config = jsonDecode(
      File('.dart_tool/mvp-test-admin.json').readAsStringSync(),
    ) as Map;
    if (config['url'] != 'http://127.0.0.1:54321') {
      throw StateError('Local test only');
    }
    final admin = SupabaseClient(
      config['url'] as String,
      config['key'] as String,
    );
    final email =
        'milex-mvp-test-${DateTime.now().microsecondsSinceEpoch}@example.test';
    const password = 'Mvp-test-only-9274!';
    String? userId;
    await MilexAuth.initialize();
    try {
      final response = await admin.auth.admin.createUser(
        AdminUserAttributes(
          email: email,
          password: password,
          emailConfirm: true,
          userMetadata: {
            'full_name': 'MVP Test Renter',
            'phone_number': '+201000000999',
            'country': 'Egypt',
          },
        ),
      );
      userId = response.user!.id;
      await MilexAuth.login(email, password);
      expect(await MilexAuth.accountType(), 'renter');
      final draft = MilexAuth.sessionDraft()..city = 'Cairo';
      await OnboardingStore.save(draft, 'address');
      expect((await OnboardingStore.load()).step, 'address');
      await OnboardingStore.save(draft, 'complete');
      expect((await OnboardingStore.load()).data.city, 'Cairo');
      final cars = CarRepository();
      await cars.load();
      expect(cars.error, isNull);
      expect(cars.cars, isNotEmpty);
      expect(cars.categories, isNotEmpty);
      final car = cars.search(query: 'Nissan Sentra').first;
      await cars.toggleFavorite(car.id);
      final restored = CarRepository();
      await restored.load();
      expect(restored.byId(car.id).isFavorite, isTrue);
      final bookings = BookingRepository();
      final key = Object();
      final pickup = DateTime.now().add(const Duration(days: 120));
      final bookingDraft = BookingDraft(
        car: car,
        pickup: pickup,
        returnAt: pickup.add(const Duration(days: 3)),
        pickupLocation: car.location,
        dropoffLocation: car.location,
      );
      final booking = await bookings.submit(bookingDraft, key);
      expect(booking.serverStatus, 'pending');
      expect(booking.totalMinor, bookingDraft.totalCents);
      expect((await bookings.submit(bookingDraft, key)).id, booking.id);
      final restoredBookings = BookingRepository();
      await restoredBookings.load();
      expect(restoredBookings.error, isNull);
      expect(restoredBookings.bookings.single.id, booking.id);
      await expectLater(
        MilexAuth.client.rpc(
          'transition_booking',
          params: {'p_booking': booking.id, 'p_status': 'confirmed'},
        ),
        throwsA(isA<PostgrestException>()),
      );
      await restoredBookings.transition(booking, 'cancelled');
      expect(restoredBookings.bookings.single.serverStatus, 'cancelled');
      draft.fullName = 'Updated MVP Renter';
      await OnboardingStore.save(draft, 'complete');
      expect(
        (await OnboardingStore.load()).data.fullName,
        'Updated MVP Renter',
      );
      await MilexAuth.client.auth.signOut();
      expect(MilexAuth.client.auth.currentSession, isNull);
      await MilexAuth.login(email, password);
      expect((await OnboardingStore.load()).step, 'complete');
      final afterLoginCars = CarRepository();
      await afterLoginCars.load();
      expect(afterLoginCars.byId(car.id).isFavorite, isTrue);
      final afterLoginBookings = BookingRepository();
      await afterLoginBookings.load();
      expect(afterLoginBookings.bookings.single.serverStatus, 'cancelled');
      await MilexAuth.client.auth.signOut();
    } finally {
      if (userId != null) {
        final rows = await admin
            .from('bookings')
            .select('id')
            .eq('owner_id', userId);
        for (final row in rows) {
          final id = row['id'] as String;
          await admin
              .from('bookings')
              .update({'current_quote_id': null})
              .eq('id', id);
          await admin.from('booking_quotes').delete().eq('booking_id', id);
          await admin
              .from('booking_status_history')
              .delete()
              .eq('booking_id', id);
          await admin.from('bookings').delete().eq('id', id);
        }
        await admin.auth.admin.deleteUser(userId);
      }
      await admin.dispose();
      await Supabase.instance.dispose();
    }
  });
}
