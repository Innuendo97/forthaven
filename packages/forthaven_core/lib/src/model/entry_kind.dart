/// Discriminated union of supported entry payload shapes (design §3.2).
enum EntryKind {
  password('password'),
  secureNote('secure_note'),
  identity('identity'),
  card('card'),
  sshKey('ssh_key'),
  totp('totp'),
  fileBlob('file_blob'),
  custom('custom');

  const EntryKind(this.wireName);

  /// Stable JSON serialization label.
  final String wireName;

  static EntryKind fromWireName(String name) {
    for (final v in EntryKind.values) {
      if (v.wireName == name) return v;
    }
    throw ArgumentError.value(name, 'name', 'unknown EntryKind');
  }
}
