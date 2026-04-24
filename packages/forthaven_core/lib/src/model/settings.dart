import 'package:meta/meta.dart';

@immutable
final class PasswordPolicy {
  const PasswordPolicy({
    required this.length,
    required this.symbols,
    required this.ambiguous,
  });

  factory PasswordPolicy.fromJson(Map<String, Object?> j) => PasswordPolicy(
        length: j['length']! as int,
        symbols: j['symbols']! as bool,
        ambiguous: j['ambiguous']! as bool,
      );

  final int length;
  final bool symbols;
  final bool ambiguous;

  Map<String, Object?> toJson() => {
        'ambiguous': ambiguous,
        'length': length,
        'symbols': symbols,
      };

  @override
  bool operator ==(Object other) =>
      other is PasswordPolicy &&
      other.length == length &&
      other.symbols == symbols &&
      other.ambiguous == ambiguous;

  @override
  int get hashCode => Object.hash(length, symbols, ambiguous);
}

@immutable
final class Settings {
  const Settings({
    required this.defaultPasswordPolicy,
    required this.autoLockSeconds,
    required this.clipboardClearSeconds,
  });

  factory Settings.fromJson(Map<String, Object?> j) => Settings(
        defaultPasswordPolicy: PasswordPolicy.fromJson(
          (j['default_password_policy']! as Map).cast<String, Object?>(),
        ),
        autoLockSeconds: j['auto_lock_seconds']! as int,
        clipboardClearSeconds: j['clipboard_clear_seconds']! as int,
      );

  static const Settings defaults = Settings(
    defaultPasswordPolicy:
        PasswordPolicy(length: 20, symbols: true, ambiguous: false),
    autoLockSeconds: 300,
    clipboardClearSeconds: 20,
  );

  final PasswordPolicy defaultPasswordPolicy;
  final int autoLockSeconds;
  final int clipboardClearSeconds;

  Map<String, Object?> toJson() => {
        'auto_lock_seconds': autoLockSeconds,
        'clipboard_clear_seconds': clipboardClearSeconds,
        'default_password_policy': defaultPasswordPolicy.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.defaultPasswordPolicy == defaultPasswordPolicy &&
      other.autoLockSeconds == autoLockSeconds &&
      other.clipboardClearSeconds == clipboardClearSeconds;

  @override
  int get hashCode => Object.hash(
        defaultPasswordPolicy,
        autoLockSeconds,
        clipboardClearSeconds,
      );
}
