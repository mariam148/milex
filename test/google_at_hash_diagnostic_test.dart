import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:milex/google_at_hash_diagnostic.dart';

String fakeToken(Map<String, Object?> payload) =>
    'header.${base64UrlEncode(utf8.encode(jsonEncode(payload))).replaceAll('=', '')}.signature';

void main() {
  test('reports only whether at_hash is present', () {
    expect(hasAtHashClaim(fakeToken({'at_hash': 'sample'})), isTrue);
    expect(hasAtHashClaim(fakeToken({'nonce': 'sample'})), isFalse);
    expect(() => hasAtHashClaim('not-a-token'), throwsFormatException);
  });
}
