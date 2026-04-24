@Tags(['slow'])
library;

import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Argon2id (production params, slow)', () {
    test(
      'regression vector at production parameters',
      () async {
        final argon = Argon2id();
        final password = SecureBytes.fromList(List<int>.filled(32, 0x01));
        final salt = Uint8List.fromList(List<int>.filled(16, 0x02));
        final params = Argon2idParams.production();

        final key = await argon.deriveKey(
          password: password,
          salt: salt,
          params: params,
        );

        // Captured once at production params; treat as behavioural
        // contract for the cryptography package.
        const expectedHex = <int>[
          0xfe, 0xdd, 0x80, 0x2b, 0x86, 0xb1, 0x72, 0x30, //
          0x84, 0x3c, 0x6d, 0x3f, 0x02, 0x5c, 0x81, 0xd3, //
          0xf4, 0x72, 0xfb, 0xf9, 0xda, 0xaf, 0x26, 0x89, //
          0x7f, 0xa8, 0x88, 0x44, 0x73, 0x21, 0x67, 0xec, //
        ];
        expect(key.bytes, equals(expectedHex));

        key.dispose();
        password.dispose();
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  });
}
