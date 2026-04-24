// ignore_for_file: cascade_invocations, lines_longer_than_80_chars

import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

Uint8List hex(String s) {
  final cleaned = s.replaceAll(RegExp(r'\s'), '');
  return Uint8List.fromList([
    for (var i = 0; i < cleaned.length; i += 2)
      int.parse(cleaned.substring(i, i + 2), radix: 16),
  ]);
}

void main() {
  group('HKDF-SHA256 (RFC 5869)', () {
    test('A.1 — basic test case', () async {
      final ikm = SecureBytes.fromList(
        hex('0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b'),
      );
      final salt = hex('000102030405060708090a0b0c');
      final info = hex('f0f1f2f3f4f5f6f7f8f9');
      final expected = hex(
        '3cb25f25faacd57a90434f64d0362f2a'
        '2d2d0a90cf1a5a4c5db02d56ecc4c5bf'
        '34007208d5b887185865',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: salt,
        info: info,
        length: 42,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('A.2 — longer inputs/outputs', () async {
      final ikm = SecureBytes.fromList(
        hex(
          '000102030405060708090a0b0c0d0e0f'
          '101112131415161718191a1b1c1d1e1f'
          '202122232425262728292a2b2c2d2e2f'
          '303132333435363738393a3b3c3d3e3f'
          '404142434445464748494a4b4c4d4e4f',
        ),
      );
      final salt = hex(
        '606162636465666768696a6b6c6d6e6f'
        '707172737475767778797a7b7c7d7e7f'
        '808182838485868788898a8b8c8d8e8f'
        '909192939495969798999a9b9c9d9e9f'
        'a0a1a2a3a4a5a6a7a8a9aaabacadaeaf',
      );
      final info = hex(
        'b0b1b2b3b4b5b6b7b8b9babbbcbdbebf'
        'c0c1c2c3c4c5c6c7c8c9cacbcccdcecf'
        'd0d1d2d3d4d5d6d7d8d9dadbdcdddedf'
        'e0e1e2e3e4e5e6e7e8e9eaebecedeeef'
        'f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff',
      );
      final expected = hex(
        'b11e398dc80327a1c8e7f78c596a4934'
        '4f012eda2d4efad8a050cc4c19afa97c'
        '59045a99cac7827271cb41c65e590e09'
        'da3275600c2f09b8367793a9aca3db71'
        'cc30c58179ec3e87c14c01d5c1f3434f'
        '1d87',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: salt,
        info: info,
        length: 82,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('A.3 — zero-length salt and info', () async {
      final ikm = SecureBytes.fromList(
        hex('0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b'),
      );
      final expected = hex(
        '8da4e775a563c18f715f802a063c5a31'
        'b8a11f5c5ee1879ec3454e5f3c738d2d'
        '9d201395faa4b61a96c8',
      );

      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: Uint8List(0),
        info: Uint8List(0),
        length: 42,
      );
      expect(okm, equals(expected));
      ikm.dispose();
    });

    test('default output length is 32', () async {
      final ikm = SecureBytes.fromList(utf8.encode('master_key'));
      final okm = await Hkdf.deriveSha256(
        ikm: ikm,
        salt: utf8.encode('salt'),
        info: utf8.encode('forthaven-data-v1'),
      );
      expect(okm.length, equals(32));
      ikm.dispose();
    });
  });
}
