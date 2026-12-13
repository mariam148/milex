# MILEX MVP deliverables

- `milex-debug.apk`: connected Android debug build, local emulator backend `http://10.0.2.2:54321`.
- `milex-debug.apk.sha256`: checksum.
- `live-renter-test.txt`: live Supabase renter integration result.
- `owner-authorization-test.txt`: rollback-only SQL authorization result; no temporary Owner account was created.
- `screenshots/widget-home.png`, `widget-profile.png`, `widget-bookings.png`: actual Flutter-rendered offline layouts, not connected device journeys.
- `screenshots/android-onboarding.png`: actual emulator screenshot after restoring the existing authenticated renter to its saved onboarding step, using software rendering.
- `screenshots/android-launch.png`: initial Android splash capture, retained as launch-diagnostic evidence.

See `../../docs/LOCAL_SETUP.md` for setup and `../../docs/TEST_REPORT.md` for exact verification coverage and limitations. Flutter source is preserved in the project; migrations and sample seed are under `../../supabase/`. Do not distribute ignored `.dart_tool` test credentials.
