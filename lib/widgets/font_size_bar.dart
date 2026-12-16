import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_journey/providers/settings_provider.dart'; // adaptez le chemin

/// Barre de contrôle de taille de police flottante en bas de page.
class FontSizeBar extends ConsumerStatefulWidget {
  final double fontSize;
  final ValueChanged<double> onChanged;

  const FontSizeBar({
    super.key,
    required this.fontSize,
    required this.onChanged,
  });

  @override
  ConsumerState<FontSizeBar> createState() => _FontSizeBarState();
}

class _FontSizeBarState extends ConsumerState<FontSizeBar> {
  late double _current;

  @override
  void initState() {
    super.initState();
    _current = widget.fontSize;
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(settingsProvider.notifier);
    final minFontSize = notifier.minFontSize;
    final maxFontSize = notifier.maxFontSize;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF1A2E42),
        border: Border(top: BorderSide(color: Color(0xFF243D56))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.text_fields_rounded, color: Color(0xFF8A9BAD), size: 16),
              const SizedBox(width: 10),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: const Color(0xFFD4A84B),
                    inactiveTrackColor: const Color(0xFF243D56),
                    thumbColor: const Color(0xFFD4A84B),
                    overlayColor: const Color(0xFFD4A84B).withValues(alpha: 0.15),
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                  ),
                  child: Slider(
                    value: _current,
                    min: minFontSize,
                    max: maxFontSize,
                    divisions: 9,
                    onChanged: (val) {
                      setState(() => _current = val);
                      widget.onChanged(val);
                    },
                    onChangeEnd: (val) async {
                      final prefs = await SharedPreferences.getInstance();
                      await notifier.setFontSize(val, prefs);
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_current.toInt()}',
                style: TextStyle(fontFamily: 'Nunito',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFD4A84B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}