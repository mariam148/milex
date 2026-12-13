# Feature mapping

Status reflects the checked-in application at audit time, before backend integration.

| Screen / Feature | Existing Implementation | Required Backend | Integration Status |
|---|---|---|---|
| Splash, sign-up, login | UI navigation and local validation; phone fields | Auth, email collection, OAuth, session restoration | Not integrated |
| Forgot / create password | UI-only flow | Auth recovery, redirects and password update | Not integrated |
| Photo, license, address onboarding | Local draft and image picker | Profile, private license storage, validation | Not integrated |
| Home, all cars, category, search, filters | In-memory sample inventory and filtering | Read-only catalog and availability | Not integrated |
| Car details, favorites | Sample details and session-only favorites | Catalog and user-scoped favorites | Not integrated |
| Booking summary and payment | Local quote and simulated confirmation | Atomic booking, server pricing, isolated test payment | Not integrated |
| Booking confirmation, bookings, details | In-memory booking list and derived status | User-owned bookings, history and cancellation | Not integrated |
| Profile and settings | In-memory profile and preferences | Profile and secure photo storage | Not integrated |
| Roadside help, nearby mechanics | Local illustrative request and providers | Persisted requests and provider data if service is supported | Not integrated |
| Car health and diagnostic details | Illustrative diagnostic records | Authorized vehicle/maintenance data if available | Not integrated |
| Support | Static help and demo navigation | Support service only if actually provided | Not integrated |
| Notifications | Home placeholder | User-scoped notification records | Not integrated |

No review submission screen was found. Do not infer a live review, telemetry, emergency dispatch, or real payment service from the visual demo.
