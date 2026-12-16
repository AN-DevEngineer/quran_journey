import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final double arabicFontSize;
  final int readingMode;

  const SettingsState({
    this.arabicFontSize = 20.0,
    this.readingMode = 1,
  });

  SettingsState copyWith({double? arabicFontSize, int? readingMode}) =>
      SettingsState(
        arabicFontSize: arabicFontSize ?? this.arabicFontSize,
        readingMode: readingMode ?? this.readingMode,
      );
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<SettingsState> {
  static const double _min = 14.0;
  static const double _max = 32.0;

  @override
  SettingsState build() => const SettingsState();

  void init(SharedPreferences prefs) {
    state = SettingsState(
      arabicFontSize: prefs.getDouble('arabic_font_size') ?? 20.0,
      readingMode: prefs.getInt('reading_mode') ?? 1,
    );
  }

  Future<void> setFontSize(double size, SharedPreferences prefs) async {
    final v = size.clamp(_min, _max);
    await prefs.setDouble('arabic_font_size', v);
    state = state.copyWith(arabicFontSize: v);
  }

  Future<void> setReadingMode(int mode, SharedPreferences prefs) async {
    await prefs.setInt('reading_mode', mode);
    state = state.copyWith(readingMode: mode);
  }

  double get minFontSize => _min;
  double get maxFontSize => _max;
}

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});
