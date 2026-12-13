# Implementation plan

1. Install Docker Desktop and the Supabase CLI, initialize using the CLI, and verify the local stack before generating configuration. Keep credentials outside the repository.
2. Design and exercise migrations for the catalog, profiles, favorites, bookings, payment records, notifications and the existing assistance features. Add indexes, foreign keys, ownership policies and storage policies. Use a database exclusion constraint or equivalent concurrency-safe mechanism to reject overlapping active bookings.
3. Implement and test server-side booking creation, pricing, cancellation, payment idempotency and status history. Restrict payment transitions to a trusted development-only server endpoint. Explicitly settle fee, tax, expiry and cancellation rules.
4. Add centralized Supabase configuration and authentication. Adapt the existing phone-only forms minimally to collect email, configure OAuth and recovery redirects, and persist sessions. Verify local email and Google flows separately.
5. Replace catalog, favorite, booking and profile demo paths with asynchronous repositories and meaningful loading, error and empty states. Integrate private image uploads with validated types, sizes and signed access. Preserve the existing visual design and routes.
6. Integrate additional features only where real backing data and workflows exist; clearly identify unavailable dispatch, telemetry or payment capabilities.
7. Run migrations and multi-user RLS/storage tests, concurrent booking tests, Flutter analyzer and tests, and device/emulator end-to-end checks. Record actual results and complete local setup documentation.

The current environment has Flutter but Docker and Supabase CLI were not found on PATH. No local stack or security tests can be verified until those prerequisites are available.
