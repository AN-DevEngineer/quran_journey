import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsState {
  final double arabicFontSize;

  const SettingsState({
    this.arabicFontSize = 20.0,
  });

  SettingsState copyWith({double? arabicFontSize}) =>
      SettingsState(
        arabicFontSize: arabicFontSize ?? this.arabicFontSize,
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
    );
  }

  Future<void> setFontSize(double size, SharedPreferences prefs) async {
    final v = size.clamp(_min, _max);
    await prefs.setDouble('arabic_font_size', v);
    state = state.copyWith(arabicFontSize: v);
  }

  double get minFontSize => _min;
  double get maxFontSize => _max;
}

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});
