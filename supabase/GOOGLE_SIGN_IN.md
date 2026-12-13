# Google Sign-In for local Android development

Google credentials are not present in this workspace. The Google provider remains disabled in the running local stack until they are supplied. Google sign-in has not yet been verified end to end.

1. In Google Cloud's Google Auth Platform, create or select a project and configure the consent screen. If the app is in Testing mode, add your Google account as a test user.
2. Create an OAuth client of type **Android** with package `com.example.milex` and debug certificate SHA-1 `89:69:95:43:8C:2C:E9:79:E2:3E:7C:E1:8D:05:B0:9F:AC:A3:0E:99`. The fingerprint belongs to this machine's debug keystore; recheck it if the keystore changes.
3. In the same Google Cloud project create a **Web application** OAuth client. Keep its Client ID and Client Secret. The native Android ID-token flow uses the Web Client ID as `GOOGLE_WEB_CLIENT_ID`. Google credentials must never be put in Flutter source; the Web Client Secret must never be included in the app.
4. For a separate browser-based Supabase OAuth callback, add `http://127.0.0.1:54321/auth/v1/callback` as a Web client authorized redirect URI. Native Android ID-token exchange does not use that browser callback or the password-recovery deep link. The existing `io.milex.app://reset-password` redirect remains dedicated to password recovery.
5. Create `supabase/.env.local` (already ignored by `supabase/.gitignore`) containing the following, substituting your actual Web values locally. Do not share the secret in chat or commit the file:

   ```dotenv
   MILEX_GOOGLE_WEB_CLIENT_ID=your-web-client-id.apps.googleusercontent.com
   MILEX_GOOGLE_CLIENT_SECRET=your-web-client-secret
   ```

6. Merge this object into the existing `auth.external` object in `supabase/config.jsonc`; do not replace the existing Apple configuration:

   ```jsonc
   "google": {
     "enabled": true,
     "client_id": "env(MILEX_GOOGLE_WEB_CLIENT_ID)",
     "secret": "env(MILEX_GOOGLE_CLIENT_SECRET)",
     "skip_nonce_check": false
   }
   ```

   CLI 3.6.0 reads `supabase/.env.local`. After saving the credentials and configuration, run `npx.cmd --no-install supabase stop` followed by `npx.cmd --no-install supabase start` from the project root. Confirm the stack and existing data before and after restarting. Do not run `db reset`, `stop --no-backup` (which deletes data volumes), or `stop --all`.
7. Build or run the Android app using the existing local Supabase URL and anon key and add `--dart-define=GOOGLE_WEB_CLIENT_ID=<your-web-client-id>`. This client ID is public configuration, not the client secret. For the emulator use `http://10.0.2.2:54321` as `SUPABASE_URL`. A normal connected build without the Web ID reports that Google Sign-In is not configured.
8. Sign a Google account into the existing Pixel 7 Pro emulator and test signup, login, role, onboarding, logout, session restoration and error cases before declaring Phase 3 complete.

Android Credential Manager receives a newly generated SHA-256 nonce for each attempt; Supabase receives the corresponding raw nonce and validates the ID token. The `google_sign_in` 7.2.0 singleton cannot accept a fresh nonce on each request, so Android uses a small Credential Manager bridge instead. Other platforms do not yet support this flow. Credential Manager supplies an ID token without an access token; if an ID token contains an `at_hash` claim, the app rejects it rather than omit the matching access token. Real Google and Supabase validation still requires the credentials above and an end-to-end test.
