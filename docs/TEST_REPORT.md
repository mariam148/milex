# MILEX final verification report

Date: 2026-12-13. Branch: `feature/supabase-foundation`.

## Verified results

| Check | Result | Scope |
| --- | --- | --- |
| `flutter analyze --no-pub` | PASS, no issues | Entire project, including new source and test tools |
| `flutter test --no-pub` | PASS, 56 tests | Existing 54 regressions plus request-key and persisted-booking tests |
| Live local Flutter renter integration | PASS | Actual Supabase Auth, PostgreSQL/RLS, catalog, search, onboarding save/restore, favorites persistence, booking RPC/quote, idempotent retry, history restoration, rejected renter approval, cancellation, profile edit, logout/re-login |
| `supabase/tests/phase2.sql` | PASS | Catalog, profile/document isolation, favorite uniqueness, quote totals, booking transitions, confirmed overlap exclusion, price changes and private documents |
| `supabase/tests/owner_renter.sql` | PASS | Single Owner constraint; Owner car/category create and update; blocked renter create/update; forged metadata and self-promotion rejected; private catalog/profile/draft isolation; anonymous protected-data access rejected |
| `supabase/tests/mvp_guards.sql` | PASS | Reject incomplete onboarding, past pickups and excessive rental duration |
| Final layout screenshot test | PASS | Home, Profile and Bookings at Pixel 7 Pro dimensions; Flutter widget renders |
| Android debug build | PASS | Connected local debug APK built successfully (197,231,184 bytes) |
| Android launch | PASS with emulator software rendering | APK installed with app data preserved; existing authenticated renter restored to saved Driver's License step without modifying its draft. Default emulator GPU first-frame rendering remains an environment limitation. |

The first integration-test attempt failed because Flutter's widget test binding blocks HTTP by default. The explicitly invoked local integration test now enables real HTTP; it passed against the running backend. An early regression run caught duplicate favorite notifications, which were fixed before the final 56-test pass. These failed attempts are not counted as final passing checks.

## Database preservation

The local database began with 30 cars, six categories, one user and zero Owner assignments. The additive `20261213000100_mvp_booking_guards.sql` migration was applied without resetting the database. SQL test fixtures were rolled back. The live Flutter test created a uniquely named temporary renter, cleaned up its quotes/history/bookings, and removed only that test account. After the test: 30 cars, one user, zero Owner assignments and zero remaining test accounts. No existing user was promoted or deleted.

## Delivered implementation

- Existing browsing routes now use published Supabase catalog/category data; search/filter operates on those loaded records.
- Favorites persist by authenticated account. Logout clears only client state.
- Booking requests and accepted quotes persist through the existing server RPC. A stable UUID prevents duplicate submission on retry.
- My Bookings reloads saved status and allows pending-request cancellation. Submitted requests are labeled pending Owner approval; payment stays simulated.
- The Owner screen implements car creation/edit/publication and request approval/cancellation/completion. RLS and server transitions enforce access, prices and reservation conflicts.
- Profile edits and onboarding drafts persist; saved data restores on login.
- Existing authentication, migrations, Google nonce/token code, UI identity and demo integrations were preserved.

## Screenshots

`artifacts/mvp/screenshots/widget-home.png`, `widget-profile.png`, and `widget-bookings.png` are actual Flutter-rendered layout captures in the preserved offline mode. They are not Android device screenshots or proof of connected screen interactions. The Profile capture was visually inspected. `artifacts/mvp/screenshots/android-onboarding.png` is an actual emulator capture of the preserved authenticated session restored to its saved Driver's License step. No onboarding values were submitted or changed. The first default-GPU launch stalled at the native splash; software rendering with Impeller disabled opened the UI. The software-rendering launch flags and an alternative software-GPU cold boot are documented in setup; the renderer workaround is a local environment limitation, not a verified default-GPU launch.

## Limits and outstanding interactive checks

- Owner permissions and transitions passed SQL tests. Android Owner UI testing remains unverified because no temporary Owner account was created. The user explicitly chose database authorization tests only. The expanded existing SQL fixtures run in a transaction and roll back; no real account or Owner assignment was created or changed.
- No external Google OAuth configuration or interactive Google token exchange was verified. Google login remains an optional limitation; the secure existing implementation and nonce tests are preserved.
- Email/password login and session restoration passed live tests. Interactive signup email confirmation, photo picking/upload on Android and recovery deep links still require manual device verification; the existing onboarding/form/nonce/recovery tests pass.
- Payment, GPS distances, OBD-II, roadside dispatch and push notifications remain simulated/future integrations. Private license drafts are not a real driver-verification service.
- Inventory artwork, ratings and distances are samples. Cars without supplied artwork retain the existing missing-image placeholder.
- Catalog/request refresh is explicit; no realtime engine was added. A stale request whose daily price changes must be cancelled/recreated at the new quote before Owner approval.

## Files changed in this completion pass

Models: `lib/models/car_model.dart`, `lib/models/booking_model.dart`.

Repositories/session: `lib/repositories/car_repository.dart`, `lib/repositories/booking_repository.dart`, `lib/services/demo_session.dart`, `lib/services/onboarding_store.dart`.

Screens: `home_screen.dart`, `filters_screen.dart`, `booking_summary_screen.dart`, `secure_payment_screen.dart`, `booking_confirmed_screen.dart`, `my_bookings_screen.dart`, `booking_details_screen.dart`, `owner_home_screen.dart`, `profile_settings_screen.dart`. `my_profile_screen.dart` received formatter-only changes while retaining the existing design.

Backend: new additive MVP migration and `supabase/tests/mvp_guards.sql`; `supabase/tests/phase2.sql` now prepares completed-onboarding fixtures required by the new guard. The Owner/Renter SQL suite was expanded to cover the five requested authorization checks. Existing migrations and seed were preserved.

Verification/setup: `test/connected_rental_test.dart`, `tool/connected_mvp_test.dart`, `tool/capture_mvp_test.dart`, `tool/prepare_mvp_config.cjs`, generated screenshot artifacts, and current documentation in `docs/` and Supabase setup pointers.

No dependencies were added in this completion pass. No commit or push was performed. All pre-existing tracked modifications and untracked files remain present.

## APK artifact

`artifacts/mvp/milex-debug.apk` targets the local Android Emulator backend at `http://10.0.2.2:54321`. SHA-256: `F0002125EF0C81039A478DEB324F619878C8703AAD0C523E3D80B905AEC1CFD6`. The same build is at `build/app/outputs/flutter-apk/app-debug.apk`. Source remains in the workspace under `lib/` and `android/`; migrations and sample seed remain under `supabase/`.
