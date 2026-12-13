# MILEX MVP setup

The app supports a connected local Supabase mode and the preserved offline demo. Use connected mode for the academic MVP. Database resets, Git commits and pushes are not needed.

## Prerequisites

Use the Flutter SDK required by `pubspec.yaml`, Android SDK/JDK, Docker Desktop, and the existing npm Supabase CLI (`npm ci` if dependencies are absent). Start Docker Desktop, then:

```powershell
npx.cmd --no-install supabase start
npx.cmd --no-install supabase migration up
npx.cmd --no-install supabase status
flutter pub get
```

`migration up` applies pending migrations to the existing database. **Never use `supabase db reset` on the project database.** The current database already contains 30 cars and six categories. For a new empty database only, apply `supabase/seed.sql`; it uses conflict-safe inserts. Do not run a seed to overwrite Owner-edited inventory.

## Local Android build

```powershell
node tool/prepare_mvp_config.cjs
flutter build apk --debug --no-pub --dart-define-from-file=.dart_tool/mvp-android.json
flutter run --no-pub --dart-define-from-file=.dart_tool/mvp-android.json
```

The configuration helper reads the existing local CLI status. Android settings contain only the public anon key and `http://10.0.2.2:54321`, the Android Emulator address for the host. It also prepares ignored local integration-test settings. The privileged test key is never included in the app configuration. Do not copy `.dart_tool/mvp-test-admin.json` into source, artifacts or an APK.

A physical Android device needs a reachable computer LAN URL instead of `10.0.2.2`. Keep local services on a trusted development network. Debug-only cleartext access is intentional; this APK is not a production release. Without both Supabase defines, the preserved offline demo runs.

If this Windows machine needs its existing reviewed local Gradle trust store, use:

```powershell
$env:JAVA_TOOL_OPTIONS = '-Djavax.net.ssl.trustStore=' + (Join-Path (Get-Location) '.dart_tool\milex-gradle-cacerts') + ' -Djavax.net.ssl.trustStorePassword=changeit'
```

This machine-specific file is not distributed. Do not disable TLS verification on another machine.

## Accounts and single Owner

Register accounts through the app. New accounts are Renters. Complete profile photo, license draft and address onboarding; progress persists by account. Email confirmation, when enabled locally, uses the local email viewer at `http://127.0.0.1:54324` (check current CLI status).

The inspected database has an existing account but no Owner assignment. Its role was intentionally not changed. After registering or identifying your own account, assign it locally using your actual email, with a database operator session:

```sql
insert into public.admin_roles(user_id)
select id from auth.users where email = 'YOUR_OWNER_EMAIL';
```

A database unique index prevents a second Owner. Never expose an Owner assignment control or database/service-role key to renters. Log out and back in after assignment. The Owner landing page manages cars (add/edit/publish/hide) and all booking requests (approve/cancel/complete). Cars are hidden instead of deleted, preserving booking history. Seed categories are loaded from Supabase; no extra category-management UI is required for the MVP.

## Rental flow

Renter Home loads published categories/cars and account favorites. Search/filter runs over the loaded Supabase catalog. Select a car, choose future rental dates and locations, continue through the explicitly simulated payment screen, and submit. PostgreSQL creates a pending request and authoritative quote atomically. The Owner approves it; confirmed overlapping intervals are rejected by the database. Renters refresh My Bookings for current status and can cancel pending requests. Favorites and bookings survive logout/re-login.

The sample quote uses a 5% service fee and 8% tax. No card details are collected. If the Owner changes the daily price before approving an existing request, approval fails safely; cancel the stale request and submit again at the new price.

## Verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --dart-define-from-file=.dart_tool/mvp-local.json tool/connected_mvp_test.dart
Get-Content supabase/tests/phase2.sql -Raw | docker exec -i supabase_db_milex psql -U postgres -d postgres
Get-Content supabase/tests/owner_renter.sql -Raw | docker exec -i supabase_db_milex psql -U postgres -d postgres
Get-Content supabase/tests/mvp_guards.sql -Raw | docker exec -i supabase_db_milex psql -U postgres -d postgres
```

The SQL suites use transactions and roll back their fixtures. The live Flutter test creates a uniquely named local test renter and explicitly cleans up only that renter's bookings and account. The Owner fixture suites assume the development database has no assigned Owner; after assigning your Owner, use an isolated test database for those fixtures rather than changing the assignment.

`flutter test --no-pub tool/capture_mvp_test.dart` produces Flutter-rendered offline layout screenshots. These are labeled widget renders and do not prove a connected Android user journey.

## Known limits

Google Sign-In's existing nonce/token flow is preserved. External OAuth client IDs, SHA certificates and an interactive Google exchange were not verified; Google login is optional and disabled without its build-time client ID. See `supabase/GOOGLE_SIGN_IN.md`.

Payments, GPS distances, OBD-II diagnostics, roadside dispatch, push notifications and support chat are simulated or future integrations. Inventory images/ratings/distances are sample content; missing vehicle artwork uses the existing placeholder. License onboarding stores private drafts and images, not a real identity-verification service. Do not present pending license drafts as verified drivers. Password recovery's email/deep-link flow is implemented but requires matching local URLs and separate interactive verification. Refresh fetches updates; no new realtime subscription system was added.

## Emulator graphics troubleshooting

On this host, the emulator's default GPU path stalled at Android's splash screen even after Supabase initialization completed. The unchanged APK successfully rendered and restored its saved session with Flutter software rendering and Impeller disabled:

```powershell
flutter run --no-pub --no-enable-impeller --enable-software-rendering --dart-define-from-file=.dart_tool/mvp-android.json
```

For an already installed APK on a running emulator:

```powershell
adb shell am force-stop com.example.milex
adb shell am start -n com.example.milex/.MainActivity --ez enable-software-rendering true --ez enable-impeller false
```

Both flags are required together: Impeller does not support Flutter software rendering. This is a development-emulator workaround; no renderer change was applied to production code. The APK build and verified live renter backend flow are independent of this host graphics issue.
