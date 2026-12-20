import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/utils/challenge_planner.dart';

// Le calcul des challenges sur le vrai Coran (quran.json) et le vrai ordre des
// sourates (surah_order.json), cycle complet par cycle complet.

Future<List<ChallengeSurah>> _loadOrdered() async {
  final quran = json.decode(await rootBundle.loadString('assets/data/quran.json'))
      as List;
  final order =
      (json.decode(await rootBundle.loadString('assets/data/surah_order.json'))
              as List)
          .cast<int>();
  final bySurah = <int, ChallengeSurah>{};
  for (final s in quran) {
    final verses = (s['verses'] as List)
        .where((v) => (v['verse'] as int) > 0)
        .toList()
      ..sort((a, b) => (a['verse'] as int).compareTo(b['verse'] as int));
    bySurah[s['surah'] as int] = ChallengeSurah(
      s['surah'] as int,
      [for (final v in verses) v['total_chars'] as int],
    );
  }
  return [for (final n in order) bySurah[n]!];
}

class _Cycle {
  final List<List<PlannedChallenge>> days;
  _Cycle(this.days);

  int get challenges => days.fold<int>(0, (sum, d) => sum + d.length);
  int dayChars(List<PlannedChallenge> day) =>
      day.fold<int>(0, (sum, c) => sum + c.chars);
}

/// Joue un cycle complet : chaque jour repart d'un budget neuf, jusqu'à ce que
/// toutes les sourates aient été proposées.
_Cycle _runCycle(List<ChallengeSurah> ordered, int budget) {
  final proposed = <ChallengeRange>[];
  final days = <List<PlannedChallenge>>[];

  for (var guard = 0; guard < 5000; guard++) {
    var used = 0;
    var count = 0;
    final day = <PlannedChallenge>[];
    ChallengeStop? stop;

    while (true) {
      final plan = ChallengePlanner.next(
        ordered: ordered,
        proposed: proposed,
        budget: budget,
        usedToday: used,
        countToday: count,
      );
      final c = plan.challenge;
      if (c == null) {
        stop = plan.stop;
        break;
      }
      proposed.add(ChallengeRange(c.surah, c.startVerse, c.endVerse));
      day.add(c);
      used += c.chars;
      count++;
    }

    if (day.isNotEmpty) days.add(day);
    if (stop == ChallengeStop.cycleCompleted) return _Cycle(days);
    expect(day, isNotEmpty, reason: 'jour sans challenge avant la fin du cycle');
  }
  fail('le cycle ne se termine pas');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<ChallengeSurah> ordered;
  setUpAll(() async => ordered = await _loadOrdered());

  test('le minimum est de 659 caractères (les 5 premières sourates)', () {
    expect(ordered.length, 114);
    expect(ChallengePlanner.minBudget(ordered), 659);
    expect(ordered.take(5).map((s) => s.number).toList(),
        [108, 112, 103, 113, 114]);
  });

  test('le premier jour : les 5 premières sourates en entier, quel que soit le budget',
      () {
    for (final budget in [659, 5000, 15000]) {
      final day = _runCycle(ordered, budget).days.first;
      expect(day.map((c) => c.surah).toList(), [108, 112, 103, 113, 114],
          reason: 'budget $budget');
      expect(day.every((c) => c.wholeSurah), isTrue, reason: 'budget $budget');
      expect(day.map((c) => c.chars).toList(), [93, 102, 148, 156, 160]);
    }
  });

  // Durée d'un cycle complet selon le budget (valeurs de référence vérifiées
  // avec un calcul indépendant) : (jours, challenges).
  const expectedCycles = <int, (int, int)>{
    659: (1059, 1124),
    2000: (350, 397),
    5000: (139, 201),
    10000: (72, 142),
    15000: (57, 144),
  };

  for (final entry in expectedCycles.entries) {
    test('budget ${entry.key} : cycle de ${entry.value.$1} jours', () {
      final cycle = _runCycle(ordered, entry.key);
      expect(cycle.days.length, entry.value.$1);
      expect(cycle.challenges, entry.value.$2);
    });
  }

  test('chaque verset est proposé exactement une fois par cycle', () {
    final total =
        ordered.fold<int>(0, (sum, s) => sum + s.verses);
    for (final budget in [659, 2000, 5000, 10000, 15000]) {
      final seen = <String>{};
      for (final day in _runCycle(ordered, budget).days) {
        for (final c in day) {
          for (var v = c.startVerse; v <= c.endVerse; v++) {
            expect(seen.add('${c.surah}_$v'), isTrue,
                reason: 'verset ${c.surah}:$v proposé deux fois (budget $budget)');
          }
        }
      }
      expect(seen.length, total, reason: 'budget $budget');
    }
  });

  test('jamais plus de 5 challenges par jour, jamais plus de 15 000 caractères',
      () {
    for (final budget in [659, 2000, 5000, 10000, 15000]) {
      final cycle = _runCycle(ordered, budget);
      for (final day in cycle.days) {
        expect(day.length, lessThanOrEqualTo(5), reason: 'budget $budget');
        expect(cycle.dayChars(day), lessThanOrEqualTo(15000),
            reason: 'budget $budget');
      }
    }
  });

  test('un lecteur au budget maximal fait un cycle en 57 jours, pas plus de 15 000 par jour',
      () {
    final cycle = _runCycle(ordered, 15000);
    final maxDay = cycle.days.map(cycle.dayChars).reduce((a, b) => a > b ? a : b);
    expect(maxDay, 15000);
  });
}
