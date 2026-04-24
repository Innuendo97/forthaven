import 'package:forthaven_core/forthaven_core.dart';
import 'package:test/test.dart';

void main() {
  group('Vault exceptions', () {
    test('WrongPassphraseException toString is fixed', () {
      expect(
        WrongPassphraseException().toString(),
        equals('WrongPassphraseException: authentication failed'),
      );
    });

    test('UnsupportedFormatVersionException carries the version', () {
      final e = UnsupportedFormatVersionException(99);
      expect(e.version, equals(99));
      expect(e.toString(), contains('99'));
      expect(e.toString(), contains('UnsupportedFormatVersionException'));
    });

    test('InvalidVaultFormatException implements FormatException contract', () {
      final e = InvalidVaultFormatException('bad bytes');
      expect(e.message, equals('bad bytes'));
      expect(e.source, isNull);
      expect(e.offset, isNull);
      expect(e.toString(), contains('bad bytes'));
    });
  });
}
