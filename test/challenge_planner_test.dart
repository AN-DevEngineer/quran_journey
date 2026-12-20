import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/utils/challenge_planner.dart';

// Tests du calcul des challenges (logique pure). Les sourates de test sont
// décrites par les caractères de chacun de leurs versets.

// 30 caractères en 3 versets
const _tiny = ChallengeSurah(1, [10, 10, 10]);
// 80 caractères en 2 versets
const _small = ChallengeSurah(2, [40, 40]);
// 500 caractères en 10 versets
final _medium = ChallengeSurah(3, List.filled(10, 50));
// 2 000 caractères en 20 versets
final _large = ChallengeSurah(4, List.filled(20, 100));

List<ChallengeSurah> _order() => [_tiny, _small, _medium, _large];

ChallengePlan _plan({
  List<ChallengeSurah>? ordered,
  List<ChallengeRange> proposed = const [],
  int budget = 500,
  int used = 0,
  int count = 0,
}) =>
    ChallengePlanner.next(
      ordered: ordered ?? _order(),
      proposed: proposed,
      budget: budget,
      usedToday: used,
      countToday: count,
    );

/// Le challenge attendu (le test échoue avec la raison de l'arrêt sinon).
PlannedChallenge _challenge(ChallengePlan plan) {
  expect(plan.challenge, isNotNull, reason: 'arrêt : ${plan.stop}');
  return plan.challenge!;
}

void main() {
  group('budget', () {
    test('le minimum est la somme des 5 premières sourates de l\'ordre', () {
      final ordered = [
        _tiny,
        _small,
        _medium,
        _large,
        const ChallengeSurah(5, [10, 10, 10, 10, 10]), // 50
        const ChallengeSurah(6, [1000]), // 6e : ignorée
      ];
      expect(ChallengePlanner.minBudget(ordered), 30 + 80 + 500 + 2000 + 50);
    });

    test('moyenne nulle ou faible : le budget est le minimum', () {
      expect(ChallengePlanner.budgetFor(averageChars: 0, minBudget: 659), 659);
      expect(ChallengePlanner.budgetFor(averageChars: 100, minBudget: 659), 659);
    });

    test('moyenne normale : arrondie à l\'entier', () {
      expect(
          ChallengePlanner.budgetFor(averageChars: 5000.4, minBudget: 659), 5000);
      expect(ChallengePlanner.budgetFor(averageChars: 12345.6, minBudget: 659),
          12346);
    });

    test('gros lecteur : le budget est plafonné à 15 000', () {
      expect(
          ChallengePlanner.budgetFor(averageChars: 40000, minBudget: 659), 15000);
      expect(ChallengePlanner.maxBudgetChars, 15000);
    });
  });

  group('sourate entière', () {
    test('une sourate qui tient dans le budget est proposée en entier', () {
      final c = _challenge(_plan());
      expect(
          (c.surah, c.startVerse, c.endVerse, c.chars, c.wholeSurah),
          (1, 1, 3, 30, true));
    });

    test('la suivante est proposée avec le budget restant', () {
      final c = _challenge(_plan(
        proposed: const [ChallengeRange(1, 1, 3)],
        used: 30,
        count: 1,
      ));
      expect((c.surah, c.startVerse, c.endVerse, c.wholeSurah), (2, 1, 2, true));
    });

    test('une sourate entamée reprend au verset suivant et va jusqu\'à la fin',
        () {
      final c = _challenge(_plan(
        ordered: [_medium],
        proposed: const [ChallengeRange(3, 1, 4)],
      ));
      expect((c.surah, c.startVerse, c.endVerse, c.chars), (3, 5, 10, 300));
      expect(c.wholeSurah, isFalse); // c'est le reste de la sourate
    });
  });

  group('une sourate courte n\'est pas coupée', () {
    test('elle reste entière même au 5e challenge, malgré un budget dépassé', () {
      final short = const ChallengeSurah(5, [60, 60]); // 120 caractères
      // Budget 500, déjà 480 de consommés, 4 challenges faits : il reste 20.
      final c = _challenge(_plan(
        ordered: [short],
        used: 480,
        count: 4,
      ));
      expect((c.surah, c.chars, c.wholeSurah), (5, 120, true));
    });

    test('tolérance de +50 % sur le budget restant', () {
      // 550 caractères pour un budget de 400 : 550 <= 1,5 x 400 = 600
      final fits = ChallengeSurah(6, List.filled(11, 50));
      expect(_challenge(_plan(ordered: [fits], budget: 400)).wholeSurah, isTrue);

      // 650 caractères : au-delà de 600, on coupe
      final tooBig = ChallengeSurah(6, List.filled(13, 50));
      final c = _challenge(_plan(ordered: [tooBig], budget: 400));
      expect((c.startVerse, c.endVerse, c.chars, c.wholeSurah), (1, 8, 400, false));
    });

    test('une sourate longue est coupée, pas proposée, s\'il reste peu de budget',
        () {
      // Budget 500, 480 consommés : il reste 20, moins d'un cinquième (100).
      final plan = _plan(ordered: [_medium], used: 480, count: 4);
      expect(plan.challenge, isNull);
      expect(plan.stop, ChallengeStop.budgetUsed);
    });
  });

  group('coupe d\'une sourate longue', () {
    test('bloc de versets entiers au plus près du budget', () {
      final c = _challenge(_plan(ordered: [_large], budget: 300));
      expect((c.startVerse, c.endVerse, c.chars, c.wholeSurah), (1, 3, 300, false));
    });

    test('jamais au milieu d\'un verset : à égalité, le bloc le plus léger', () {
      // Cible 250 : 200 (écart 50) ou 300 (écart 50) -> 200
      final c = _challenge(_plan(ordered: [_large], budget: 250));
      expect((c.endVerse, c.chars), (2, 200));
    });

    test('au plus près par excès quand c\'est plus proche', () {
      // Cible 260 : 200 (écart 60) ou 300 (écart 40) -> 300
      final c = _challenge(_plan(ordered: [_large], budget: 260));
      expect((c.endVerse, c.chars), (3, 300));
    });

    test('au moins un verset, même plus long que la cible', () {
      final longFirst =
          ChallengeSurah(7, [500, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10]);
      final c = _challenge(_plan(ordered: [longFirst], budget: 100));
      expect((c.startVerse, c.endVerse, c.chars), (1, 1, 500));
    });

    test('le lendemain reprend au verset suivant', () {
      final c = _challenge(_plan(
        ordered: [_large],
        budget: 300,
        proposed: const [ChallengeRange(4, 1, 3)],
      ));
      expect((c.startVerse, c.endVerse), (4, 6));
    });
  });

  group('plages déjà proposées', () {
    test('des plages qui se chevauchent : on reprend après la dernière', () {
      final c = _challenge(_plan(
        ordered: [_large],
        budget: 300,
        proposed: const [ChallengeRange(4, 1, 5), ChallengeRange(4, 3, 8)],
      ));
      expect(c.startVerse, 9);
    });

    test('un trou : on reprend au premier verset non couvert', () {
      final c = _challenge(_plan(
        ordered: [_large],
        budget: 300,
        proposed: const [ChallengeRange(4, 10, 12)],
      ));
      expect(c.startVerse, 1);
    });

    test('firstUncovered', () {
      expect(ChallengePlanner.firstUncovered(_large, const []), 1);
      expect(
          ChallengePlanner.firstUncovered(
              _large, const [ChallengeRange(4, 1, 5), ChallengeRange(4, 3, 8)]),
          9);
      expect(ChallengePlanner.firstUncovered(_large, const [ChallengeRange(4, 1, 20)]),
          21);
      // Les plages d'une autre sourate sont ignorées.
      expect(ChallengePlanner.firstUncovered(_large, const [ChallengeRange(3, 1, 10)]),
          1);
    });
  });

  group('ordre et cycle', () {
    test('une sourate entièrement couverte est ignorée', () {
      final c = _challenge(_plan(proposed: const [ChallengeRange(1, 1, 3)]));
      expect(c.surah, 2);
    });

    test('toutes les sourates proposées : fin de cycle', () {
      final plan = _plan(proposed: const [
        ChallengeRange(1, 1, 3),
        ChallengeRange(2, 1, 2),
        ChallengeRange(3, 1, 10),
        ChallengeRange(4, 1, 20),
      ]);
      expect(plan.challenge, isNull);
      expect(plan.stop, ChallengeStop.cycleCompleted);
    });
  });

  group('fin de journée', () {
    test('5 challenges par jour au plus', () {
      final plan = _plan(count: 5);
      expect(plan.challenge, isNull);
      expect(plan.stop, ChallengeStop.dailyLimit);
    });

    test('budget consommé : plus de challenge', () {
      final plan = _plan(used: 500, count: 2);
      expect(plan.stop, ChallengeStop.budgetUsed);
    });

    test('il y a toujours un premier challenge dans la journée', () {
      expect(_plan(used: 500, count: 0).challenge, isNotNull);
    });

    test('plafond atteint : plus de challenge', () {
      final plan = _plan(budget: 15000, used: 15000, count: 1);
      expect(plan.stop, ChallengeStop.capReached);
    });
  });

  group('plafond de 15 000 caractères', () {
    final big = ChallengeSurah(8, List.filled(100, 300)); // 30 000

    test('un bloc ne dépasse pas le plafond', () {
      final c = _challenge(_plan(ordered: [big], budget: 15000));
      expect((c.startVerse, c.endVerse, c.chars), (1, 50, 15000));
    });

    test('la tolérance sur une sourate courte ne dépasse pas le plafond', () {
      // 16 000 caractères : sous 1,5 x 15 000, mais au-dessus du plafond.
      final over = ChallengeSurah(9, List.filled(80, 200));
      final c = _challenge(_plan(ordered: [over], budget: 15000));
      expect((c.startVerse, c.endVerse, c.chars, c.wholeSurah),
          (1, 75, 15000, false));
    });

    test('la place restante sous le plafond limite le bloc', () {
      // 12 000 déjà proposés : il reste 3 000.
      final c = _challenge(_plan(ordered: [big], budget: 15000, used: 12000, count: 1));
      expect((c.startVerse, c.endVerse, c.chars), (1, 10, 3000));
    });
  });
}
