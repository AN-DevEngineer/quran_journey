// goal_format.dart
//
// Les textes affichés par les écrans des objectifs, regroupés ici en logique
// pure (aucun widget) pour pouvoir les tester : « Al-Baqarah 142 → 157 »,
// « Juz 12, 17 à 20 », « 13 jours restants »…

import 'package:quran_journey/utils/goal_planner.dart';

class GoalFormat {
  GoalFormat._();

  static const _months = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
    'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  /// Nombre de pages d'un juz dans un mushaf standard (environ).
  static const int pagesPerJuz = 20;

  /// L'extrait en toutes lettres.
  ///  - une sourate        : « Al-Baqarah 142 → 157 »
  ///  - un seul verset     : « Al-Ikhlas 1 »
  ///  - deux sourates      : « Al-Baqarah 285 → 286 · Aal-E-Imran 1 → 10 »
  static String extractLabel(GoalExtract extract, Map<int, String> surahNames) {
    return extract.segments.map((s) {
      final name = surahNames[s.surah] ?? 'Sourate ${s.surah}';
      return s.startVerse == s.endVerse
          ? '$name ${s.startVerse}'
          : '$name ${s.startVerse} → ${s.endVerse}';
    }).join(' · ');
  }

  /// Les juz d'un objectif : « Juz 12, 17 à 20 ». Trois juz consécutifs ou plus
  /// sont regroupés ; deux restent séparés (« Juz 5, 6 »).
  static String juzLabel(Iterable<int> juz) {
    final sorted = juz.toSet().toList()..sort();
    if (sorted.isEmpty) return '';

    final parts = <String>[];
    var i = 0;
    while (i < sorted.length) {
      var j = i;
      while (j + 1 < sorted.length && sorted[j + 1] == sorted[j] + 1) {
        j++;
      }
      if (j - i + 1 >= 3) {
        parts.add('${sorted[i]} à ${sorted[j]}');
      } else {
        for (var k = i; k <= j; k++) {
          parts.add('${sorted[k]}');
        }
      }
      i = j + 1;
    }
    return 'Juz ${parts.join(', ')}';
  }

  /// « 1 jour », « 21 jours ».
  static String durationLabel(int days) => days == 1 ? '1 jour' : '$days jours';

  /// Jours restants, aujourd'hui compris.
  static String daysLeftLabel(int daysLeft) {
    if (daysLeft <= 0) return 'Échéance dépassée';
    if (daysLeft == 1) return 'Dernier jour';
    return '$daysLeft jours restants';
  }

  static String paceLabel(GoalPace pace) {
    switch (pace) {
      case GoalPace.done:
        return 'Objectif terminé';
      case GoalPace.ahead:
        return 'En avance';
      case GoalPace.onTrack:
        return 'Dans le rythme';
      case GoalPace.behind:
        return 'En retard';
    }
  }

  /// « 2026-06-01 » → « 1 juin ».
  static String dateLabel(String iso) {
    final d = GoalPlanner.parseDay(iso);
    return '${d.day} ${_months[d.month - 1]}';
  }

  /// « 1 juin → 21 juin ».
  static String dateRangeLabel(String startIso, String endIso) =>
      '${dateLabel(startIso)} → ${dateLabel(endIso)}';

  /// 1234 → « 1 234 » (espace fine insécable).
  static String number(int n) {
    final digits = n.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('\u202F');
      buffer.write(digits[i]);
    }
    return '${n < 0 ? '-' : ''}$buffer';
  }

  /// Pages à lire par jour pour [juzCount] juz en [days] jours.
  static double pagesPerDay(int juzCount, int days) =>
      days <= 0 ? 0 : juzCount * pagesPerJuz / days;

  /// 4.76 → « 4,8 » ; 5.0 → « 5 » ; 12.4 → « 12 ».
  static String pagesLabel(double pages) {
    var text = pages >= 10 ? pages.round().toString() : pages.toStringAsFixed(1);
    if (text.endsWith('.0')) text = text.substring(0, text.length - 2);
    return text.replaceAll('.', ',');
  }
}
