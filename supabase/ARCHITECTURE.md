# MILEX backend foundation

Phase 2 SQL has now been added; see [PHASE_2_IMPLEMENTATION.md](PHASE_2_IMPLEMENTATION.md) for actual behavior and test limits. The Flutter demo is not yet integrated.

For the refined Phase 2 proposal, including the field dictionary, policy matrix, booking lifecycle, and outstanding decisions, see [PHASE_2_SCHEMA_PROPOSAL.md](PHASE_2_SCHEMA_PROPOSAL.md). It supersedes the preliminary outline below where the two differ.

The Flutter app remains a local demo and has no backend repositories or real authenticated accounts. The local database now has Phase 2 application tables and storage policies; the description below records the earlier audit and design proposal.

## Current application

The main entry opens signup; splash and welcome screens also exist. Signup collects a name, phone, password and country, then passes an in-memory onboarding draft through photo, license and address screens. Login and recovery are demo previews. `DemoNavigation` and `DemoSession` own local navigation and session state; only the Remember Me checkbox uses shared preferences. Profile photos and license images are in-memory bytes. `CarRepository` exposes the 30 sample cars and six categories, filters and in-memory favorites. `BookingRepository` stores demo confirmations in memory. Diagnostics, mechanics, assistance, location and payment are simulated.

Booking quotes round the daily price to cents, charge each started 24-hour interval, then round 5% service fee and 8% tax to cents. Current active/upcoming/past labels are derived from dates, and are distinct from future persisted booking statuses.

## Intended design (not implemented)

Supabase Auth will own email/password credentials and sessions; phone and country remain profile data. A future phone OTP provider can be added separately. Profiles and private document metadata will belong to auth users; private storage paths, signed URLs, uploads and deletions need owner-only policies and validation. Catalog and category records will retain the sample values and asset paths. Favorites will be unique per user and car.

Bookings will use pending, confirmed, cancelled and completed states, preserve a price snapshot and ownership, and be created through a transaction that calculates exact minor-unit totals. Confirmed overlapping rentals must be rejected using a concurrency-safe database constraint. Pending requests will not permanently block availability. Any temporary hold requires separate approval. The dummy acknowledgement is not a payment. Status transitions, ownership and payment fields require server-side enforcement; RLS alone does not validate every privileged transition.

```mermaid
erDiagram
    AUTH_USER ||--|| PROFILE : owns
    AUTH_USER ||--o{ USER_DOCUMENT : owns
    AUTH_USER ||--o{ FAVORITE : owns
    AUTH_USER ||--o{ BOOKING : owns
    CAR_CATEGORY ||--o{ CAR : groups
    CAR ||--o{ FAVORITE : selected
    CAR ||--o{ BOOKING : reserved
    BOOKING ||--o{ BOOKING_STATUS_HISTORY : records
```

This is a proposal, not an implemented schema. Do not store service-role credentials in Flutter. Security policies, signed URLs, validation and concurrent access tests belong to subsequent phases. Document retention and deletion requirements must be decided before production. Recovery redirect domains and Android deep links, email delivery, booking status transition authority, cancellation rules, and handling timezone changes also require decisions or configuration. Sample vehicles and locations must remain clearly identified as such.

### Proposed records and constraints

- `profiles`: one row per `auth.users` UUID; name, phone, country, address, photo object reference and onboarding state. Email and passwords remain managed by Auth. Owner-only reads and permitted profile updates.
- `user_documents`: UUID, owner, document kind, private object path and license metadata; unique object paths and owner-only access. File validation, signed access, deletion and database/storage consistency require explicit implementation.
- `car_categories`: UUID, unique stable seed key, label, representative asset and publication flag.
- `cars`: UUID, unique existing demo ID as seed key, category FK, existing sample model attributes, image asset path, currency and daily price in integer minor units, publication flag and timestamps. Public reads only for published catalog entries.
- `favorites`: UUID, owner FK, car FK and creation timestamp; unique owner/car pair with owner-only access.
- `bookings`: UUID, owner and car FKs, unique reference, timestamps for pickup and return, locations, price and currency snapshots, rental days, fee, tax, total and status. Positive interval and monetary constraints apply. A partial exclusion constraint over half-open time ranges would apply to confirmed bookings only. A trusted transaction calculates the quote and creates the request; clients cannot set privileged status or prices.
- `booking_status_history`: UUID, booking FK, status, timestamp and trusted actor information; owner can read history but cannot forge transitions.

Every mutable application table should have creation and update timestamps where applicable; identity and catalog identifiers should remain stable across idempotent seeds. A payment table is deferred until there is a real payment event or approved status to represent. Country reference data is deferred because the existing app contains a small fixed selection, not a maintained authoritative dataset. No holds or expiry rules are specified.

## Test coverage and integration risk

The nine existing test files cover startup, demo authentication and recovery, onboarding, catalog and filtering, home, booking and simulated features, layout, and local logout. Several explicitly require demo behavior and no network. Future integration needs injectable implementations or a maintained demo mode, without weakening these assertions. New integration tests must independently exercise multi-user RLS, private storage, booking ownership, server-side pricing and concurrent overlap protection.

The original baseline reported a 34-pixel horizontal overflow in the 320x568 large-text `MyProfileScreen` test. The profile header label was made flexible. The full `flutter test --no-pub` run passed all 44 tests, including both large-text sizes; `flutter analyze --no-pub` reported no issues.
