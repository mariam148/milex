import 'package:flutter_test/flutter_test.dart';
import 'package:milex/models/onboarding_data.dart';
import 'package:milex/screens/account_gate_screen.dart';
import 'package:milex/screens/profile_photo_screen.dart';
import 'package:milex/screens/drivers_license_screen.dart';
import 'package:milex/screens/current_address_screen.dart';
import 'package:milex/screens/home_screen.dart';
import 'package:milex/screens/owner_home_screen.dart';

void main() {
  test('each saved renter step resumes with its own draft', () {
    final draft = OnboardingData(userId: 'renter', country: 'Egypt')
      ..licenseNumber = 'draft-license'
      ..city = 'Cairo';
    final photo = onboardingDestination('renter', 'photo', draft);
    final license = onboardingDestination('renter', 'license', draft);
    final address = onboardingDestination('renter', 'address', draft);
    final home = onboardingDestination('renter', 'complete', draft);
    expect(photo, isA<ProfilePhotoScreen>());
    expect((photo as ProfilePhotoScreen).data, same(draft));
    expect(license, isA<DriversLicenseScreen>());
    expect(
      (license as DriversLicenseScreen).data.licenseNumber,
      'draft-license',
    );
    expect(address, isA<CurrentAddressScreen>());
    expect((address as CurrentAddressScreen).data.city, 'Cairo');
    expect(home, isA<HomeScreen>());
    expect((home as HomeScreen).onboardingData, same(draft));
  });

  test('owner opens owner home regardless of renter onboarding state', () {
    expect(
      onboardingDestination('owner', 'photo', OnboardingData()),
      isA<OwnerHomeScreen>(),
    );
  });

  test('unknown onboarding state is rejected', () {
    expect(
      () => onboardingDestination('renter', 'unknown', OnboardingData()),
      throwsStateError,
    );
  });
}
