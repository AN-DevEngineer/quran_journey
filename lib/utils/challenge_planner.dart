// challenge_planner.dart
//
// Logique PURE du choix des challenges : aucun accès à la base ni aux widgets,
// donc entièrement testable avec `flutter test`.
//
// Principe :
//  - Les sourates sont proposées dans l'ordre de `surah_order` (des plus courtes
//    aux plus longues), quel que soit le niveau du lecteur.
//  - Chaque jour a un BUDGET en caractères : la moyenne de lecture, bornée par un
//    minimum (les 5 premières sourates de l'ordre) et un maximum (15 000).
//  - Jusqu'à 5 challenges par jour. Un challenge est UNE sourate (ou le reste
//    d'une sourate) en entier, ou UN bloc de versets entiers.
//  - Une sourate qui tient dans le budget restant est proposée en entier. Une
//    sourate courte n'est jamais coupée : elle reste entière même si elle
//    dépasse un peu le budget (+50 %), sans jamais dépasser le plafond du jour.
//  - Sinon, on la coupe en blocs de versets ENTIERS, de la taille du budget
//    restant ; le lendemain reprend au premier verset non encore proposé.
//
// Le « déjà proposé » est lu dans les plages (sourate, début, fin) des blocs :
// on reprend au premier verset non couvert, quelle que soit la façon dont ces
// blocs ont été découpés auparavant.

import 'dart:math' as math;

/// Une sourate vue par le planificateur : les caractères de chaque verset
/// numéroté. Le verset 1 est à l'index 0 ; la Basmala (verset 0) n'en fait pas
/// partie.
class ChallengeSurah {
  final int number;
  final List<int> verseChars;

  const ChallengeSurah(this.number, this.verseChars);

  int get verses => verseChars.length;

  int get chars => verseChars.fold<int>(0, (sum, c) => sum + c);

  /// Caractères des versets de [startVerse] (inclus) jusqu'à la fin.
  int charsFrom(int startVerse) =>
      verseChars.skip(startVerse - 1).fold<int>(0, (sum, c) => sum + c);

  /// Caractères des versets de [start] à [end] inclus.
  int charsBetween(int start, int end) => verseChars
      .skip(start - 1)
      .take(end - start + 1)
      .fold<int>(0, (sum, c) => sum + c);
}

/// Une plage de versets déjà proposée (une ligne de challenge_blocks).
class ChallengeRange {
  final int surah;
  final int start;
  final int end;

  const ChallengeRange(this.surah, this.start, this.end);
}

/// Le challenge choisi.
class PlannedChallenge {
  final int surah;
  final int startVerse;
  final int endVerse;

  /// Caractères du challenge.
  final int chars;

  /// Vrai si c'est la sourate entière (du verset 1 au dernier).
  final bool wholeSurah;

  const PlannedChallenge({
    required this.surah,
    required this.startVerse,
    required this.endVerse,
    required this.chars,
    required this.wholeSurah,
  });

  @override
  String toString() => 'PlannedChallenge($surah:$startVerse-$endVerse, $chars)';
}

/// Pourquoi il n'y a plus de challenge à proposer pour l'instant.
enum ChallengeStop {
  /// Les 5 challenges du jour sont faits.
  dailyLimit,

  /// Le budget du jour est consommé (ou il en reste trop peu pour une sourate
  /// longue).
  budgetUsed,

  /// Le plafond du jour est atteint.
  capReached,

  /// Toutes les sourates ont été proposées : le cycle est terminé.
  cycleCompleted,
}

class ChallengePlan {
  final PlannedChallenge? challenge;
  final ChallengeStop? stop;

  const ChallengePlan.challenge(PlannedChallenge this.challenge) : stop = null;

  const ChallengePlan.stop(ChallengeStop this.stop) : challenge = null;
}

class ChallengePlanner {
  ChallengePlanner._();

  /// Nombre maximal de challenges par jour.
  static const int maxPerDay = 5;

  /// Plafond de la journée, en caractères (environ un hizb et demi).
  static const int maxBudgetChars = 15000;

  /// Une sourate dont le reste ne dépasse pas ce multiple du budget restant
  /// reste entière.
  static const double shortTolerance = 1.5;

  /// Fraction du budget du jour en dessous de laquelle on ne fabrique pas de
  /// nouveau bloc (ni de petit bloc de fin de journée).
  static const double minTailFraction = 0.2;

  /// Nombre de sourates qui définissent le minimum.
  static const int minSurahCount = 5;

  /// Budget minimal : les caractères des premières sourates de l'ordre.
  static int minBudget(List<ChallengeSurah> ordered) => ordered
      .take(minSurahCount)
      .fold<int>(0, (sum, s) => sum + s.chars);

  /// Budget du jour : la moyenne de lecture (en caractères par jour), bornée
  /// entre [minBudget] et [maxBudgetChars].
  static int budgetFor({
    required double averageChars,
    required int minBudget,
  }) =>
      math.max(minBudget, math.min(maxBudgetChars, averageChars.round()));

  /// Premier verset (à partir de 1) qui n'est couvert par aucune des [ranges].
  /// Retourne `surah.verses + 1` si la sourate est entièrement couverte.
  static int firstUncovered(
      ChallengeSurah surah, Iterable<ChallengeRange> ranges) {
    final covered = List<bool>.filled(surah.verses + 2, false);
    for (final r in ranges) {
      if (r.surah != surah.number) continue;
      for (var v = math.max(1, r.start); v <= math.min(r.end, surah.verses); v++) {
        covered[v] = true;
      }
    }
    for (var v = 1; v <= surah.verses; v++) {
      if (!covered[v]) return v;
    }
    return surah.verses + 1;
  }

  /// Nombre de versets de [surah] couverts par au moins une des [ranges].
  static int coveredVerses(
      ChallengeSurah surah, Iterable<ChallengeRange> ranges) {
    final covered = <int>{};
    for (final r in ranges) {
      if (r.surah != surah.number) continue;
      for (var v = math.max(1, r.start); v <= math.min(r.end, surah.verses); v++) {
        covered.add(v);
      }
    }
    return covered.length;
  }

  /// Choisit le prochain challenge de la journée.
  ///
  /// - [ordered] : les sourates dans l'ordre de proposition.
  /// - [proposed] : toutes les plages déjà proposées dans le cycle en cours.
  /// - [budget] : budget du jour (voir [budgetFor]).
  /// - [usedToday] : caractères déjà proposés aujourd'hui.
  /// - [countToday] : nombre de challenges déjà créés aujourd'hui.
  ///
  /// Il y a toujours un premier challenge dans la journée (sauf fin de cycle).
  static ChallengePlan next({
    required List<ChallengeSurah> ordered,
    required Iterable<ChallengeRange> proposed,
    required int budget,
    required int usedToday,
    required int countToday,
  }) {
    if (countToday >= maxPerDay) {
      return const ChallengePlan.stop(ChallengeStop.dailyLimit);
    }

    final remaining = budget - usedToday;
    final room = maxBudgetChars - usedToday;
    if (countToday > 0) {
      if (room <= 0) return const ChallengePlan.stop(ChallengeStop.capReached);
      if (remaining <= 0) {
        return const ChallengePlan.stop(ChallengeStop.budgetUsed);
      }
    }

    // Première sourate de l'ordre qui n'est pas entièrement couverte.
    final bySurah = <int, List<ChallengeRange>>{};
    for (final r in proposed) {
      bySurah.putIfAbsent(r.surah, () => []).add(r);
    }
    ChallengeSurah? surah;
    var cursor = 1;
    for (final s in ordered) {
      final c = firstUncovered(s, bySurah[s.number] ?? const []);
      if (c <= s.verses) {
        surah = s;
        cursor = c;
        break;
      }
    }
    if (surah == null) {
      return const ChallengePlan.stop(ChallengeStop.cycleCompleted);
    }

    final restChars = surah.charsFrom(cursor);
    final tailFloor = budget * minTailFraction;

    // Sourate (ou reste de sourate) courte : entière, même si elle dépasse un peu
    // le budget restant, du moment que le plafond du jour est respecté.
    final tolerance = shortTolerance * math.max(remaining.toDouble(), tailFloor);
    if (restChars <= tolerance && restChars <= room) {
      return ChallengePlan.challenge(PlannedChallenge(
        surah: surah.number,
        startVerse: cursor,
        endVerse: surah.verses,
        chars: restChars,
        wholeSurah: cursor == 1,
      ));
    }

    // Sourate longue : on la coupe, sauf s'il ne reste presque plus de budget.
    if (countToday > 0 && remaining < tailFloor) {
      return const ChallengePlan.stop(ChallengeStop.budgetUsed);
    }
    if (countToday > 0 && surah.verseChars[cursor - 1] > room) {
      return const ChallengePlan.stop(ChallengeStop.capReached);
    }

    // Bloc de versets ENTIERS, au plus près du budget restant (jamais en dessous
    // d'un cinquième du budget du jour), sans dépasser le plafond.
    final target =
        math.min(math.max(remaining.toDouble(), tailFloor), room.toDouble());
    var acc = 0;
    var end = cursor - 1;
    for (var v = cursor; v <= surah.verses; v++) {
      final c = surah.verseChars[v - 1];
      if (acc > 0 && acc + c > room) break;
      // À égalité, on garde le bloc le plus léger.
      if (acc > 0 && acc + c > target && (acc + c - target) >= (target - acc)) {
        break;
      }
      acc += c;
      end = v;
    }

    return ChallengePlan.challenge(PlannedChallenge(
      surah: surah.number,
      startVerse: cursor,
      endVerse: end,
      chars: acc,
      wholeSurah: cursor == 1 && end == surah.verses,
    ));
  }
}
