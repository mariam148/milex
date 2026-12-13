import 'package:flutter_test/flutter_test.dart';
import 'package:milex/auth/supabase_auth_service.dart';

void main() {
  test(
    'Google sign in fails clearly when local configuration is missing',
    () async {
      expect(
        MilexAuth.signInWithGoogle(),
        throwsA(
          isA<GoogleLoginFailure>().having(
            (error) => error.message,
            'message',
            'Google Sign-In is not configured for this build.',
          ),
        ),
      );
    },
  );
}
