class WrongPassphraseException implements Exception {
  WrongPassphraseException();
  @override
  String toString() => 'WrongPassphraseException: authentication failed';
}

class UnsupportedFormatVersionException implements Exception {
  UnsupportedFormatVersionException(this.version);
  final int version;
  @override
  String toString() =>
      'UnsupportedFormatVersionException: '
      'format version $version is not supported';
}

class InvalidVaultFormatException implements FormatException {
  InvalidVaultFormatException(this.message);

  @override
  final String message;

  @override
  Object? get source => null;

  @override
  int? get offset => null;

  @override
  String toString() => 'InvalidVaultFormatException: $message';
}
