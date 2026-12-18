import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _textScaleKey = 'reading_text_scale';
const String _extraSpacingKey = 'reading_extra_spacing';
const String _hapticsEnabledKey = 'haptics_enabled';

/// User-selectable app-wide text size multiplier for reading comfort.
enum ReadingTextScale {
  standard,
  large,
  extraLarge;

  double get factor => switch (this) {
        ReadingTextScale.standard => 1.0,
        ReadingTextScale.large => 1.15,
        ReadingTextScale.extraLarge => 1.30,
      };

  String get label => switch (this) {
        ReadingTextScale.standard => 'Standard',
        ReadingTextScale.large => 'Large',
        ReadingTextScale.extraLarge => 'Extra Large',
      };
}

/// Immutable snapshot of reading comfort and haptic feedback preferences.
class ReadingPreferences {
  const ReadingPreferences({
    this.textScale = ReadingTextScale.standard,
    this.extraLetterSpacing = false,
    this.hapticsEnabled = true,
  });

  final ReadingTextScale textScale;
  final bool extraLetterSpacing;
  final bool hapticsEnabled;

  ReadingPreferences copyWith({
    ReadingTextScale? textScale,
    bool? extraLetterSpacing,
    bool? hapticsEnabled,
  }) {
    return ReadingPreferences(
      textScale: textScale ?? this.textScale,
      extraLetterSpacing: extraLetterSpacing ?? this.extraLetterSpacing,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ReadingPreferences &&
        other.textScale == textScale &&
        other.extraLetterSpacing == extraLetterSpacing &&
        other.hapticsEnabled == hapticsEnabled;
  }

  @override
  int get hashCode =>
      Object.hash(textScale, extraLetterSpacing, hapticsEnabled);
}

/// Global gate for tactile keycap haptic feedback.
///
/// Kept in sync with [ReadingPreferences.hapticsEnabled] by
/// [ReadingPreferencesNotifier] so leaf widgets like keycaps and phonics tiles
/// can trigger haptics synchronously without subscribing to a provider.
abstract final class AppHaptics {
  static bool enabled = true;

  static void lightImpact() {
    if (enabled) {
      HapticFeedback.lightImpact();
    }
  }
}

/// Manages [ReadingPreferences] persisted in [SharedPreferences].
class ReadingPreferencesNotifier extends AsyncNotifier<ReadingPreferences> {
  @override
  Future<ReadingPreferences> build() async {
    final prefs = await SharedPreferences.getInstance();
    final storedScale = prefs.getString(_textScaleKey);
    final textScale = _parseTextScale(storedScale);
    final extraLetterSpacing = prefs.getBool(_extraSpacingKey) ?? false;
    final hapticsEnabled = prefs.getBool(_hapticsEnabledKey) ?? true;

    AppHaptics.enabled = hapticsEnabled;

    return ReadingPreferences(
      textScale: textScale,
      extraLetterSpacing: extraLetterSpacing,
      hapticsEnabled: hapticsEnabled,
    );
  }

  Future<void> setTextScale(ReadingTextScale scale) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_textScaleKey, scale.name);
    final current = state.asData?.value ?? await future;
    state = AsyncData(current.copyWith(textScale: scale));
  }

  Future<void> setExtraLetterSpacing(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_extraSpacingKey, enabled);
    final current = state.asData?.value ?? await future;
    state = AsyncData(current.copyWith(extraLetterSpacing: enabled));
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    AppHaptics.enabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticsEnabledKey, enabled);
    final current = state.asData?.value ?? await future;
    state = AsyncData(current.copyWith(hapticsEnabled: enabled));
  }

  ReadingTextScale _parseTextScale(String? raw) => switch (raw) {
        'large' => ReadingTextScale.large,
        'extraLarge' => ReadingTextScale.extraLarge,
        _ => ReadingTextScale.standard,
      };
}

final readingPreferencesProvider =
    AsyncNotifierProvider<ReadingPreferencesNotifier, ReadingPreferences>(
  ReadingPreferencesNotifier.new,
);
