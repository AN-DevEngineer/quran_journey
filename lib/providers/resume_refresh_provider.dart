// resume_refresh_provider.dart
//
// Rafraîchit ce qui dépend de l'heure ou du jour quand l'app revient au premier
// plan. Sans cela, une app restée en mémoire pendant la nuit continuerait à
// afficher la veille (suggestions, verset du jour, challenge, extrait de
// l'objectif, streak) jusqu'au prochain verset coché ou au prochain lancement.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quran_journey/providers/challenge_provider.dart';
import 'package:quran_journey/providers/clock_provider.dart';
import 'package:quran_journey/providers/daily_verse_provider.dart';
import 'package:quran_journey/providers/goal_provider.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:quran_journey/providers/suggestions_provider.dart';

final resumeRefresherProvider =
    Provider<ResumeRefresher>((ref) => ResumeRefresher(ref));

class ResumeRefresher {
  final Ref _ref;

  /// Dernier jour vu (« AAAA-MM-JJ »). Au départ : le jour du lancement.
  String _lastDay;

  ResumeRefresher(Ref ref)
      : _ref = ref,
        _lastDay = _dayOf(ref.read(clockProvider)());

  static String _dayOf(DateTime d) => d.toIso8601String().substring(0, 10);

  /// À appeler à chaque retour de l'app au premier plan.
  ///
  /// - À chaque retour : les suggestions (fenêtres horaires) et le challenge
  ///   (création automatique après 8h) sont recalculés.
  /// - Si la date a changé depuis le dernier retour : la progression (streak),
  ///   le verset du jour et l'extrait de l'objectif le sont aussi.
  Future<void> onResume() async {
    final today = _dayOf(_ref.read(clockProvider)());
    final dayChanged = today != _lastDay;
    _lastDay = today;

    _ref.invalidate(suggestionsProvider);
    _ref.invalidate(challengeProvider);

    if (!dayChanged) return;

    await _ref.read(progressProvider.notifier).refresh();
    _ref.invalidate(dailyVerseProvider);
    _ref.invalidate(goalProvider);
  }
}
