# Phase 2 implementation and local verification

The Flutter app remains a local demo and is not connected to these tables. The SQL migrations create profiles, protected admin role assignments, driver licenses and document metadata, catalog, favorites, bookings, immutable accepted quotes and status history. There is no payment table or payment success state. Initial catalog values remain sample-only.

Admin membership is stored in `public.admin_roles`, inaccessible to clients. A trusted database operator must assign or revoke it directly; there is no public registration or profile-based elevation. `is_milex_admin()` checks this table. Booking creation, quote acceptance and transitions use restricted security-definer functions with a fixed search path. Customers can cancel their pending booking; admins alone can confirm pending bookings or cancel/complete confirmed bookings. Confirmed intervals have a GiST exclusion constraint using half-open timestamp ranges. Pending requests do not block inventory. Booking quotes are append-only to clients, preserve old amounts, and confirmation checks the current catalog price against the last accepted quote.

`pickup_at` and `return_at` are `timestamptz` instants; corresponding IANA zone names are validated at request creation. UI conversion is not implemented in this phase. License metadata is separate from front/back storage objects. Owners register uploaded paths, which resets review; admin review can verify or reject. Unregistering metadata resets verification and returns the path for deletion via the Storage API. The storage trigger prevents deletion of a registered object. Expiry is refreshed by `refresh_license_expiry`; no background scheduler is configured, so callers must refresh before relying on persisted status. Verification does not imply legal identity validation. Phone verification is reserved for a future trusted provider; user changes clear it, and verified normalized numbers have a partial unique index.

Both private buckets allow JPEG, PNG and WebP up to 10 MiB as initial technical limits; review these settings before production. Storage API validates declared MIME and size, not image contents. Signed URL generation and end-to-end file upload/deletion belong to integration and remain unverified. Storage/database operations are separate: clients must retry deletion or clean orphaned objects after failures. Retention, backup and account deletion policies require business/legal approval before production. Do not expose a service-role key to Flutter.

To apply pending migrations and seed an already running stack in PowerShell:

```powershell
$env:Path = "$env:LOCALAPPDATA\Programs\DockerDesktop\resources\bin;$env:Path"
npx.cmd --no-install supabase migration up
Get-Content supabase/seed.sql -Raw | docker exec -i supabase_db_milex psql -U postgres -d postgres -v ON_ERROR_STOP=1
Get-Content supabase/tests/phase2.sql -Raw | docker exec -i supabase_db_milex psql -U postgres -d postgres -v ON_ERROR_STOP=1
```

`node supabase/generate_seed.cjs` regenerates the seed from the checked-in Dart inventory. Seeds insert missing records by stable key and do not overwrite existing rows. The SQL test uses temporary fixture identities inside a rolled-back transaction. `supabase db reset` destroys local data and has not been used here. Migrations were applied to the existing local stack, not tested by recreating an empty stack. The SQL tests check sequential conflicting confirmation, not simultaneous transactions; the database exclusion constraint is designed for concurrent protection, but a concurrent integration test remains needed. Storage API upload, signed URL and deletion need end-to-end tests. Vector logging remains a separate known local issue.
