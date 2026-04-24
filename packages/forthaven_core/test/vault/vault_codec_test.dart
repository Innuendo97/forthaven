// ignore_for_file: lines_longer_than_80_chars

import 'dart:convert';
import 'dart:typed_data';

import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('VaultCodec.encodeDeterministic', () {
    test('produces alphabetically sorted keys at every level', () {
      final input = <String, Object?>{
        'b': 1,
        'a': {'z': 1, 'y': 2},
        'c': [
          {'k': 1, 'j': 2},
          {'b': 3, 'a': 4},
        ],
      };
      final bytes = VaultCodec.encodeDeterministic(input);
      final s = utf8.decode(bytes);
      expect(
        s,
        equals('{"a":{"y":2,"z":1},"b":1,"c":[{"j":2,"k":1},{"a":4,"b":3}]}'),
      );
    });

    test('two model-equal vaults serialize to identical bytes', () {
      final v1 = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final v2 = Vault.emptyAt(DateTime.utc(2026, 4, 24, 12), vaultId: 'vid');
      final b1 = VaultCodec.encodeDeterministic(v1.toJson());
      final b2 = VaultCodec.encodeDeterministic(v2.toJson());
      expect(b1, equals(b2));
    });

    test('round-trip via decodeJson preserves the value', () {
      final input = <String, Object?>{
        'unicode': 'caffè ☕',
        'nested': {
          'list': [1, 2, 3],
          'flag': true,
          'maybe': null,
        },
      };
      final bytes = VaultCodec.encodeDeterministic(input);
      final back = VaultCodec.decodeJson(bytes);
      expect(back, equals(input));
    });

    test('emits UTF-8 with no whitespace', () {
      final bytes = VaultCodec.encodeDeterministic({'k': 'v'});
      expect(utf8.decode(bytes), equals('{"k":"v"}'));
    });

    test('decodeJson rejects empty input', () {
      expect(
        () => VaultCodec.decodeJson(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
