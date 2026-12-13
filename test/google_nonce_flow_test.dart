import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:milex/auth/google_nonce_flow.dart';

String token(Map<String, Object?> claims) =>
    'header.${base64UrlEncode(utf8.encode(jsonEncode(claims))).replaceAll('=', '')}.signature';

void main() {
  test(
    'each attempt pairs a fresh raw nonce with its SHA-256 request',
    () async {
      final hashes = <String>[];
      final rawNonces = <String>[];
      final flow = GoogleNonceFlow(
        requestToken: (hash) async {
          hashes.add(hash);
          return token({'nonce': hash});
        },
        exchange: (idToken, raw) async {
          rawNonces.add(raw);
          final claims = jsonDecode(
            utf8.decode(
              base64Url.decode(base64Url.normalize(idToken.split('.')[1])),
            ),
          ) as Map;
          expect(claims['nonce'], sha256.convert(utf8.encode(raw)).toString());
        },
      );
      await flow.run();
      await flow.run();
      expect(rawNonces, hasLength(2));
      expect(rawNonces[0], isNot(rawNonces[1]));
      expect(hashes[0], isNot(hashes[1]));
    },
  );

  test('cancelled attempt does not reuse its nonce on retry', () async {
    final hashes = <String>[];
    var exchanges = 0;
    final flow = GoogleNonceFlow(
      requestToken: (hash) async {
        hashes.add(hash);
        if (hashes.length == 1) throw StateError('cancelled');
        return token({'nonce': hash});
      },
      exchange: (_, _) async {
        exchanges++;
      },
    );
    await expectLater(flow.run(), throwsStateError);
    await flow.run();
    expect(hashes[0], isNot(hashes[1]));
    expect(exchanges, 1);
  });

  test('concurrent requests are rejected and a token requiring an access token is not exchanged', () async {
    final pending = Completer<String?>();
    var exchanges = 0;
    final flow = GoogleNonceFlow(
      requestToken: (_) => pending.future,
      exchange: (_, _) async {
        exchanges++;
      },
    );
    final first = flow.run();
    await expectLater(flow.run(), throwsStateError);
    pending.complete(token({'at_hash': 'requires-access-token'}));
    await expectLater(first, throwsStateError);
    expect(exchanges, 0);
  });
}
