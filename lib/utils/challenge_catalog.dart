// challenge_catalog.dart
//
// Les sourates vues par les challenges : les caractères de chaque verset et le
// nom de chaque sourate. Construit à partir du Coran chargé par l'app.

import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/utils/challenge_planner.dart';

class ChallengeCatalog {
  /// Caractères des versets, par numéro de sourate.
  final Map<int, ChallengeSurah> surahs;

  /// Noms, par numéro de sourate.
  final Map<int, String> names;

  const ChallengeCatalog({required this.surahs, required this.names});

  /// La Basmala (verset 0) n'est pas comptée.
  factory ChallengeCatalog.fromSurahs(List<Surah> list) {
    return ChallengeCatalog(
      surahs: {
        for (final s in list)
          s.surah: ChallengeSurah(s.surah, [
            for (final v in (s.verses.where((v) => v.verse > 0).toList()
              ..sort((a, b) => a.verse.compareTo(b.verse))))
              v.totalChars,
          ]),
      },
      names: {for (final s in list) s.surah: s.name},
    );
  }

  /// Les sourates dans l'ordre de proposition [order].
  List<ChallengeSurah> ordered(List<int> order) => [
        for (final n in order)
          surahs[n] ?? (throw Exception('Sourate $n introuvable')),
      ];

  String nameOf(int surah) => names[surah] ?? 'Sourate $surah';

  int versesOf(int surah) => surahs[surah]?.verses ?? 0;

  /// Caractères des versets [start] à [end] d'une sourate (0 si inconnue).
  int charsOf(int surah, int start, int end) =>
      surahs[surah]?.charsBetween(start, end) ?? 0;
}
