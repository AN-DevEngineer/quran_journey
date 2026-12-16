// goal_planner.dart
//
// Logique PURE des objectifs : aucun accès à la base de données, aucun widget.
// Tout ce qui est calculé ici (la suite de versets d'un objectif, l'extrait du
// jour, l'avancement, le rythme) peut donc être testé avec `flutter test`.
//
// Vocabulaire :
//  - séquence : tous les versets des juz choisis, dans l'ordre de lecture ;
//  - extrait  : la portion de la séquence proposée pour aujourd'hui ;
//  - clé      : "sourate_verset" (ex. "2_142"), le même format que la mémoire
//               des challenges (challenge_verse_reads).

import 'dart:math' as math;

import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';

// ─────────────────────────────────────────────────────────────────────────
// Données
// ─────────────────────────────────────────────────────────────────────────

/// Un verset de l'objectif. [chars] sert de « poids » pour répartir la lecture.
class GoalVerse {
  final int surah;
  final int verse;
  final int chars;

  const GoalVerse(this.surah, this.verse, this.chars);

  String get key => '${surah}_$verse';

  @override
  bool operator ==(Object other) =>
      other is GoalVerse &&
      other.surah == surah &&
      other.verse == verse &&
      other.chars == chars;

  @override
  int get hashCode => Object.hash(surah, verse, chars);

  @override
  String toString() => 'GoalVerse($surah:$verse, $chars)';
}

/// Une suite de versets consécutifs dans une même sourate (pour l'affichage :
/// « Al-Baqara 142 → 157 »).
class GoalSegment {
  final int surah;
  final int startVerse;
  final int endVerse;

  const GoalSegment(this.surah, this.startVerse, this.endVerse);

  @override
  bool operator ==(Object other) =>
      other is GoalSegment &&
      other.surah == surah &&
      other.startVerse == startVerse &&
      other.endVerse == endVerse;

  @override
  int get hashCode => Object.hash(surah, startVerse, endVerse);

  @override
  String toString() => 'GoalSegment($surah: $startVerse→$endVerse)';
}

/// L'extrait proposé : une suite continue de versets ENTIERS de la séquence.
class GoalExtract {
  final List<GoalVerse> verses;

  const GoalExtract(this.verses);

  static const empty = GoalExtract(<GoalVerse>[]);

  bool get isEmpty => verses.isEmpty;

  int get length => verses.length;

  GoalVerse? get first => verses.isEmpty ? null : verses.first;

  GoalVerse? get last => verses.isEmpty ? null : verses.last;

  /// Total de caractères de l'extrait (lus ou non).
  int get chars => verses.fold<int>(0, (sum, v) => sum + v.chars);

  /// Caractères restant à lire dans l'extrait.
  int unreadChars(Set<String> readKeys) => verses
      .where((v) => !readKeys.contains(v.key))
      .fold<int>(0, (sum, v) => sum + v.chars);

  /// Vrai quand tous les versets de l'extrait sont lus (vrai aussi pour un
  /// extrait vide : il ne reste rien à lire).
  bool isReadIn(Set<String> readKeys) =>
      verses.every((v) => readKeys.contains(v.key));

  /// Découpe l'extrait par sourate. Un extrait qui chevauche deux sourates
  /// donne deux segments.
  List<GoalSegment> get segments {
    final result = <GoalSegment>[];
    for (final v in verses) {
      if (result.isNotEmpty && result.last.surah == v.surah) {
        final last = result.removeLast();
        result.add(GoalSegment(last.surah, last.startVerse, v.verse));
      } else {
        result.add(GoalSegment(v.surah, v.verse, v.verse));
      }
    }
    return result;
  }
}

/// Position par rapport au rythme prévu.
enum GoalPace {
  /// Tout l'objectif est lu.
  done,

  /// Tu as déjà lu la part prévue pour aujourd'hui (ou plus).
  ahead,

  /// Tu es à jour jusqu'à hier : il reste la part d'aujourd'hui.
  onTrack,

  /// Tu as du retard sur les jours précédents.
  behind,
}

/// Photographie de l'avancement d'un objectif.
class GoalProgress {
  final int totalChars;
  final int readChars;
  final int totalVerses;
  final int readVerses;

  /// Durée totale de l'objectif en jours.
  final int daysTotal;

  /// Jours restants, aujourd'hui compris (0 = la date de fin est dépassée).
  final int daysLeft;

  /// Numéro du jour en cours, de 1 à [daysTotal].
  final int dayIndex;

  final GoalPace pace;

  const GoalProgress({
    required this.totalChars,
    required this.readChars,
    required this.totalVerses,
    required this.readVerses,
    required this.daysTotal,
    required this.daysLeft,
    required this.dayIndex,
    required this.pace,
  });

  double get fraction => totalChars == 0 ? 0 : readChars / totalChars;

  int get remainingChars => totalChars - readChars;

  int get remainingVerses => totalVerses - readVerses;
}

// ─────────────────────────────────────────────────────────────────────────
// Calculs
// ─────────────────────────────────────────────────────────────────────────

class GoalPlanner {
  GoalPlanner._();

  // ── 1. La séquence de versets ──────────────────────────────────────────

  /// Construit la suite ordonnée des versets des juz choisis.
  ///
  /// - Les juz n'ont pas besoin d'être consécutifs (12, 17, 18, 19, 20…).
  /// - Ils sont lus dans l'ordre croissant, quel que soit l'ordre de saisie.
  /// - La Basmala (verset 0) est exclue, comme partout dans l'app.
  /// - Un juz peut commencer ou finir au milieu d'une sourate : seuls les
  ///   versets de sa plage sont retenus.
  static List<GoalVerse> buildSequence({
    required List<Surah> surahs,
    required List<Juz> juzList,
    required Iterable<int> selectedJuz,
  }) {
    final surahByNumber = {for (final s in surahs) s.surah: s};
    final juzByNumber = {for (final j in juzList) j.number: j};
    final numbers = selectedJuz.toSet().toList()..sort();

    final sequence = <GoalVerse>[];
    for (final n in numbers) {
      final juz = juzByNumber[n];
      if (juz == null) throw ArgumentError('Juz inconnu : $n');

      for (var sn = juz.start.surah; sn <= juz.end.surah; sn++) {
        final surah = surahByNumber[sn];
        if (surah == null) {
          throw StateError('Sourate $sn introuvable (juz $n)');
        }
        final verses = surah.verses.where((v) => v.verse > 0).toList()
          ..sort((a, b) => a.verse.compareTo(b.verse));
        for (final v in verses) {
          if (sn == juz.start.surah && v.verse < juz.start.verse) continue;
          if (sn == juz.end.surah && v.verse > juz.end.verse) continue;
          sequence.add(GoalVerse(sn, v.verse, v.totalChars));
        }
      }
    }
    return sequence;
  }

  // ── 2. Les dates ───────────────────────────────────────────────────────
  //
  // Les dates sont des chaînes "AAAA-MM-JJ", comme partout dans l'app. Les
  // calculs se font en UTC pour ne jamais être faussés par le changement
  // d'heure (un jour local peut durer 23 h ou 25 h).

  static DateTime parseDay(String iso) {
    final p = iso.substring(0, 10).split('-');
    return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  static String formatDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Date de fin d'un objectif de [days] jours qui commence à [startIso].
  /// Le jour de départ est le jour 1 : 21 jours à partir du 1er juin se
  /// terminent le 21 juin.
  static String endDateFor(String startIso, int days) {
    assert(days >= 1, 'Un objectif dure au moins 1 jour');
    final s = parseDay(startIso);
    return formatDay(DateTime.utc(s.year, s.month, s.day + days - 1));
  }

  /// Nombre de jours entre deux dates (négatif si [toIso] est avant).
  static int daysBetween(String fromIso, String toIso) =>
      parseDay(toIso).difference(parseDay(fromIso)).inDays;

  /// Durée totale d'un objectif, bornes comprises.
  static int daysTotal(String startIso, String endIso) =>
      daysBetween(startIso, endIso) + 1;

  /// Jours restants, aujourd'hui compris. Le dernier jour vaut 1 ; une fois la
  /// date de fin dépassée, 0.
  static int daysLeft(String todayIso, String endIso) =>
      math.max(0, daysBetween(todayIso, endIso) + 1);

  // ── 3. L'extrait du jour ───────────────────────────────────────────────

  /// Propose l'extrait du jour.
  ///
  /// Principe : quota = caractères restants ÷ jours restants. L'extrait part
  /// du premier verset non lu et ajoute des versets ENTIERS. Quand le verset
  /// suivant ferait dépasser le quota, on garde celui qui rapproche le plus de
  /// la cible (à égalité, on garde l'extrait le plus léger). Un verset n'est
  /// jamais coupé, et l'extrait contient toujours au moins un verset.
  ///
  /// Le quota est recalculé à chaque appel : en retard, l'extrait grossit ;
  /// en avance, il rétrécit. Le dernier jour (ou si la date est dépassée),
  /// l'extrait contient tout ce qui reste.
  ///
  /// [readKeys] = versets déjà lus dans cet objectif (mémoire de l'objectif).
  static GoalExtract proposeExtract({
    required List<GoalVerse> sequence,
    required Set<String> readKeys,
    required int daysLeft,
  }) {
    final first = sequence.indexWhere((v) => !readKeys.contains(v.key));
    if (first == -1) return GoalExtract.empty;

    final days = math.max(1, daysLeft);
    if (days == 1) return GoalExtract(sequence.sublist(first));

    var remaining = 0;
    for (var i = first; i < sequence.length; i++) {
      if (!readKeys.contains(sequence[i].key)) remaining += sequence[i].chars;
    }
    final quota = remaining / days;

    var end = first; // dernier index retenu (au moins un verset)
    var sum = 0;
    for (var i = first; i < sequence.length; i++) {
      final verse = sequence[i];
      // Un verset déjà lu au milieu de la plage ne « coûte » rien.
      final cost = readKeys.contains(verse.key) ? 0 : verse.chars;
      final newSum = sum + cost;

      if (i == first || newSum <= quota) {
        end = i;
        sum = newSum;
        if (sum >= quota) break;
        continue;
      }

      // Ce verset fait dépasser le quota : on le prend seulement s'il
      // rapproche de la cible plus que de s'arrêter avant.
      if (newSum - quota < quota - sum) end = i;
      break;
    }
    return GoalExtract(sequence.sublist(first, end + 1));
  }

  /// « Lire la suite » : un extrait de plus, de la taille d'une journée de
  /// demain. À appeler quand l'extrait du jour est terminé ([readKeys] doit
  /// donc contenir ses versets).
  static GoalExtract proposeMore({
    required List<GoalVerse> sequence,
    required Set<String> readKeys,
    required int daysLeft,
  }) =>
      proposeExtract(
        sequence: sequence,
        readKeys: readKeys,
        daysLeft: math.max(1, daysLeft - 1),
      );

  // ── 4. Avancement et rythme ────────────────────────────────────────────

  /// Calcule l'avancement et le rythme.
  ///
  /// Le rythme compare ce qui est lu à ce qui devrait l'être : au début du
  /// jour J d'un objectif de N jours, on devrait avoir lu (J-1)/N du total, et
  /// J/N à la fin de la journée.
  static GoalProgress progress({
    required List<GoalVerse> sequence,
    required Set<String> readKeys,
    required String startDate,
    required String endDate,
    required String today,
  }) {
    var totalChars = 0;
    var readChars = 0;
    var readVerses = 0;
    for (final v in sequence) {
      totalChars += v.chars;
      if (readKeys.contains(v.key)) {
        readChars += v.chars;
        readVerses++;
      }
    }

    final total = daysTotal(startDate, endDate);
    final left = daysLeft(today, endDate);
    // Avant le début → jour 1 ; après la fin → dernier jour.
    final dayIndex = math.max(1, math.min(total, total - left + 1));

    final expectedStart = totalChars * (dayIndex - 1) / total;
    final expectedEnd = totalChars * dayIndex / total;

    final GoalPace pace;
    if (totalChars == 0 || readChars >= totalChars) {
      pace = GoalPace.done;
    } else if (readChars < expectedStart) {
      pace = GoalPace.behind;
    } else if (readChars >= expectedEnd) {
      pace = GoalPace.ahead;
    } else {
      pace = GoalPace.onTrack;
    }

    return GoalProgress(
      totalChars: totalChars,
      readChars: readChars,
      totalVerses: sequence.length,
      readVerses: readVerses,
      daysTotal: total,
      daysLeft: left,
      dayIndex: dayIndex,
      pace: pace,
    );
  }
}
