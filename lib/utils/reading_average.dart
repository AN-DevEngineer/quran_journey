// reading_average.dart
//
// Moyenne de lecture en CARACTÈRES par jour, en logique pure. Elle sert à fixer
// le budget quotidien des challenges (voir challenge_planner.dart).
//
// Règles :
//  - la fenêtre est formée des 7 jours QUI PRÉCÈDENT aujourd'hui : aujourd'hui
//    n'y est pas, pour que le budget ne bouge pas pendant la journée ;
//  - les jours sans lecture comptent (ils valent 0) : la somme est toujours
//    divisée par 7 ;
//  - toutes les lectures comptent, quelle qu'en soit la source (lecture libre,
//    challenge, suggestion ou objectif) ;
//  - le journal garde au plus une ligne par verset et par jour : un verset lu
//    plusieurs fois dans la journée ne compte qu'une fois.

import 'package:quran_journey/models/read_verse.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/goal_planner.dart';

class ReadingAverage {
  ReadingAverage._();

  /// Nombre de jours de la fenêtre.
  static const int windowDays = 7;

  /// Les [windowDays] jours qui précèdent [today] (« AAAA-MM-JJ »), du plus
  /// ancien au plus récent. Calcul en UTC : le changement d'heure ne le fausse
  /// pas.
  static List<String> windowDates(String today) {
    final t = GoalPlanner.parseDay(today);
    return [
      for (var i = windowDays; i >= 1; i--)
        GoalPlanner.formatDay(DateTime.utc(t.year, t.month, t.day - i)),
    ];
  }

  /// Caractères lus par jour, en moyenne, sur la fenêtre qui précède [today].
  /// Les versets inconnus (sourate absente, numéro hors sourate) sont ignorés.
  static double charsPerDay({
    required Iterable<ReadVerse> reads,
    required Map<int, ChallengeSurah> surahs,
    required String today,
  }) {
    final window = windowDates(today).toSet();
    var total = 0;
    for (final r in reads) {
      if (!window.contains(r.date)) continue;
      final surah = surahs[r.surah];
      if (surah == null || r.verse < 1 || r.verse > surah.verses) continue;
      total += surah.verseChars[r.verse - 1];
    }
    return total / windowDays;
  }
}
