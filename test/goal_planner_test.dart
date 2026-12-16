import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';
import 'package:quran_journey/utils/goal_planner.dart';

// ── Aides ────────────────────────────────────────────────────────────────

/// Sourate de test : une Basmala (verset 0, 5 caractères) puis un verset par
/// valeur de [chars] (verset 1, 2, 3…).
Surah _surah(int number, List<int> chars) => Surah.fromJson({
      'surah': number,
      'name': 'S$number',
      'verses': [
        {'verse': 0, 'text': 'basmala', 'total_chars': 5},
        for (var i = 0; i < chars.length; i++)
          {'verse': i + 1, 'text': 'v', 'total_chars': chars[i]},
      ],
    }, {});

Juz _juz(int number, int fromSurah, int fromVerse, int toSurah, int toVerse) =>
    Juz.fromJson({
      'juz_number': number,
      'start': {'surah': fromSurah, 'verse': fromVerse},
      'end': {'surah': toSurah, 'verse': toVerse},
    });

/// Séquence de la sourate 1 : un verset par valeur de [chars] ("1_1", "1_2"…).
List<GoalVerse> _seq(List<int> chars) => [
      for (var i = 0; i < chars.length; i++) GoalVerse(1, i + 1, chars[i]),
    ];

/// Les [n] premiers versets de la sourate 1 marqués comme lus.
Set<String> _firstRead(int n) => {for (var i = 1; i <= n; i++) '1_$i'};

List<String> _keys(GoalExtract e) => e.verses.map((v) => v.key).toList();

void main() {
  // ── La séquence de versets ─────────────────────────────────────────────
  group('buildSequence', () {
    // 3 sourates de 4 versets (10 caractères chacun), 3 juz :
    //  juz 1 : 1:1 → 2:2   (6 versets)
    //  juz 2 : 2:3 → 3:1   (3 versets)
    //  juz 3 : 3:2 → 3:4   (3 versets)
    final surahs = [
      _surah(1, [10, 10, 10, 10]),
      _surah(2, [10, 10, 10, 10]),
      _surah(3, [10, 10, 10, 10]),
    ];
    final juzList = [
      _juz(1, 1, 1, 2, 2),
      _juz(2, 2, 3, 3, 1),
      _juz(3, 3, 2, 3, 4),
    ];

    List<GoalVerse> build(List<int> selected) => GoalPlanner.buildSequence(
          surahs: surahs,
          juzList: juzList,
          selectedJuz: selected,
        );

    test('juz non consécutifs : le juz 2 est sauté', () {
      final seq = build([1, 3]);
      expect(
        seq.map((v) => v.key).toList(),
        ['1_1', '1_2', '1_3', '1_4', '2_1', '2_2', '3_2', '3_3', '3_4'],
      );
    });

    test('lus dans l\'ordre croissant, quel que soit l\'ordre de saisie', () {
      expect(build([3, 1]), build([1, 3]));
    });

    test('un juz saisi deux fois n\'est compté qu\'une fois', () {
      expect(build([1, 1]), build([1]));
    });

    test('tous les juz : chaque verset apparaît une seule fois', () {
      final seq = build([1, 2, 3]);
      expect(seq.length, 12);
      expect(seq.map((v) => v.key).toSet().length, 12);
    });

    test('la Basmala (verset 0) est exclue', () {
      expect(build([1, 2, 3]).any((v) => v.verse == 0), isFalse);
    });

    test('le poids de chaque verset est repris de la sourate', () {
      final custom = GoalPlanner.buildSequence(
        surahs: [
          _surah(1, [11, 22, 33]),
        ],
        juzList: [_juz(1, 1, 1, 1, 3)],
        selectedJuz: [1],
      );
      expect(custom.map((v) => v.chars).toList(), [11, 22, 33]);
    });

    test('un juz inconnu est refusé', () {
      expect(() => build([9]), throwsArgumentError);
    });
  });

  // ── Les dates ──────────────────────────────────────────────────────────
  group('dates', () {
    test('un objectif de 1 jour finit le jour même', () {
      expect(GoalPlanner.endDateFor('2026-06-10', 1), '2026-06-10');
    });

    test('21 jours à partir du 10 juin finissent le 30 juin', () {
      expect(GoalPlanner.endDateFor('2026-06-10', 21), '2026-06-30');
      expect(GoalPlanner.daysTotal('2026-06-10', '2026-06-30'), 21);
    });

    test('passage de mois, d\'année et année bissextile', () {
      expect(GoalPlanner.endDateFor('2026-01-30', 3), '2026-02-01');
      expect(GoalPlanner.endDateFor('2026-12-30', 3), '2027-01-01');
      expect(GoalPlanner.endDateFor('2028-02-28', 3), '2028-03-01');
    });

    test('jours restants : aujourd\'hui compte, le dernier jour vaut 1', () {
      expect(GoalPlanner.daysLeft('2026-06-10', '2026-06-30'), 21);
      expect(GoalPlanner.daysLeft('2026-06-30', '2026-06-30'), 1);
      expect(GoalPlanner.daysLeft('2026-07-01', '2026-06-30'), 0);
      expect(GoalPlanner.daysLeft('2026-07-15', '2026-06-30'), 0);
    });

    test('le changement d\'heure ne fausse pas le décompte', () {
      // Le passage à l'heure d'été en Europe a lieu le 29 mars 2026.
      expect(GoalPlanner.daysLeft('2026-03-28', '2026-04-02'), 6);
    });
  });

  // ── L'extrait du jour ──────────────────────────────────────────────────
  group('proposeExtract', () {
    test('à égalité avec le quota, on garde l\'extrait le plus léger', () {
      // 10 versets de 10 → 100 caractères sur 4 jours = quota 25.
      // 20 (écart 5) ou 30 (écart 5) : on garde 20.
      final e = GoalPlanner.proposeExtract(
        sequence: _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]),
        readKeys: {},
        daysLeft: 4,
      );
      expect(_keys(e), ['1_1', '1_2']);
    });

    test('on prend le verset qui dépasse s\'il rapproche de la cible', () {
      // Quota 25. 10 + 10 = 20, puis +7 = 27 (écart 2 < 5) → on le prend.
      final e = GoalPlanner.proposeExtract(
        sequence: _seq([10, 10, 7, 23, 10, 10, 10, 10, 10]),
        readKeys: {},
        daysLeft: 4,
      );
      expect(_keys(e), ['1_1', '1_2', '1_3']);
      expect(e.chars, 27);
    });

    test('on ne prend pas un verset qui éloigne de la cible', () {
      // Quota 25. 20, puis +14 = 34 (écart 9 > 5) → on s'arrête à 20.
      final e = GoalPlanner.proposeExtract(
        sequence: _seq([10, 10, 14, 66]),
        readKeys: {},
        daysLeft: 4,
      );
      expect(_keys(e), ['1_1', '1_2']);
    });

    test('toujours au moins un verset, même s\'il dépasse le quota', () {
      // Quota 25, mais le premier verset fait 60 : il n'est jamais coupé.
      final e = GoalPlanner.proposeExtract(
        sequence: _seq([60, 10, 10, 10, 10]),
        readKeys: {},
        daysLeft: 4,
      );
      expect(_keys(e), ['1_1']);
    });

    test('le dernier jour, l\'extrait contient tout ce qui reste', () {
      final seq = _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]);
      final last = GoalPlanner.proposeExtract(
          sequence: seq, readKeys: {}, daysLeft: 1);
      final expired = GoalPlanner.proposeExtract(
          sequence: seq, readKeys: {}, daysLeft: 0);
      expect(last.length, 10);
      expect(expired.length, 10);
    });

    test('reprend au premier verset non lu et recalcule le quota', () {
      // 3 versets lus, 70 caractères restants sur 2 jours = quota 35.
      // 30 (écart 5) ou 40 (écart 5) → on garde 30.
      final e = GoalPlanner.proposeExtract(
        sequence: _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]),
        readKeys: _firstRead(3),
        daysLeft: 2,
      );
      expect(_keys(e), ['1_4', '1_5', '1_6']);
    });

    test('tout est lu : plus d\'extrait', () {
      final seq = _seq([10, 10, 10]);
      final e = GoalPlanner.proposeExtract(
        sequence: seq,
        readKeys: _firstRead(3),
        daysLeft: 3,
      );
      expect(e.isEmpty, isTrue);
      expect(e.isReadIn(_firstRead(3)), isTrue);
    });

    test('un verset déjà lu au milieu ne compte pas dans le quota', () {
      // 1_2 est déjà lu : 90 caractères à lire sur 4 jours = quota 22,5.
      final seq = _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]);
      final read = {'1_2'};
      final e = GoalPlanner.proposeExtract(
          sequence: seq, readKeys: read, daysLeft: 4);
      expect(_keys(e), ['1_1', '1_2', '1_3']);
      expect(e.unreadChars(read), 20);
    });

    test('un extrait peut chevaucher deux sourates', () {
      final e = GoalPlanner.proposeExtract(
        sequence: const [
          GoalVerse(1, 3, 10),
          GoalVerse(1, 4, 10),
          GoalVerse(2, 1, 10),
          GoalVerse(2, 2, 10),
        ],
        readKeys: {},
        daysLeft: 1,
      );
      expect(e.segments, [GoalSegment(1, 3, 4), GoalSegment(2, 1, 2)]);
    });

    test('sur 21 jours, tout est lu à la fin et aucun jour ne dérape', () {
      // 120 versets de longueurs variées (10 à 99 caractères).
      final chars = [for (var i = 0; i < 120; i++) ((i * 37) % 90) + 10];
      final seq = _seq(chars);
      final maxVerse = chars.reduce((a, b) => a > b ? a : b);
      const days = 21;
      final read = <String>{};

      for (var day = 1; day <= days; day++) {
        final left = days - day + 1;
        final remaining = seq
            .where((v) => !read.contains(v.key))
            .fold<int>(0, (sum, v) => sum + v.chars);
        final extract =
            GoalPlanner.proposeExtract(sequence: seq, readKeys: read, daysLeft: left);

        if (remaining > 0) {
          expect(extract.isEmpty, isFalse, reason: 'jour $day');

          // Contigu et commence au premier verset non lu.
          final firstUnread = seq.indexWhere((v) => !read.contains(v.key));
          expect(extract.first, seq[firstUnread], reason: 'jour $day');
          final start = seq.indexOf(extract.first!);
          for (var i = 0; i < extract.length; i++) {
            expect(extract.verses[i], seq[start + i], reason: 'jour $day');
          }

          // Proche du quota, à un verset près.
          final quota = remaining / left;
          final amount = extract.unreadChars(read);
          expect(amount, greaterThanOrEqualTo(quota - maxVerse),
              reason: 'jour $day');
          expect(amount, lessThanOrEqualTo(quota + maxVerse),
              reason: 'jour $day');
        }
        read.addAll(extract.verses.map((v) => v.key));
      }

      expect(seq.every((v) => read.contains(v.key)), isTrue);
    });
  });

  // ── « Lire la suite » ──────────────────────────────────────────────────
  group('proposeMore', () {
    test('propose une part dimensionnée pour le lendemain', () {
      // 3 versets lus, 70 restants. Demain = 3 jours restants → quota 23,3 :
      // 20 (écart 3,3) ou 30 (écart 6,7) → 20.
      final e = GoalPlanner.proposeMore(
        sequence: _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]),
        readKeys: _firstRead(3),
        daysLeft: 4,
      );
      expect(_keys(e), ['1_4', '1_5']);
    });

    test('le dernier jour, rien de plus à proposer une fois tout lu', () {
      final e = GoalPlanner.proposeMore(
        sequence: _seq([10, 10, 10]),
        readKeys: _firstRead(3),
        daysLeft: 1,
      );
      expect(e.isEmpty, isTrue);
    });
  });

  // ── Les extraits ───────────────────────────────────────────────────────
  group('GoalExtract', () {
    test('isReadIn : vrai seulement si tous les versets sont lus', () {
      final e = GoalExtract(_seq([10, 10, 10]));
      expect(e.isReadIn({'1_1', '1_2'}), isFalse);
      expect(e.isReadIn({'1_1', '1_2', '1_3'}), isTrue);
    });

    test('un extrait dans une seule sourate donne un seul segment', () {
      final e = GoalExtract(_seq([10, 10, 10]));
      expect(e.segments, [GoalSegment(1, 1, 3)]);
    });
  });

  // ── L'avancement et le rythme ──────────────────────────────────────────
  group('progress', () {
    // 10 versets × 10 caractères = 100, objectif de 4 jours (1er → 4 juin) :
    // à lire 25 par jour.
    final seq = _seq([10, 10, 10, 10, 10, 10, 10, 10, 10, 10]);

    GoalProgress at(String today, int readVerses) => GoalPlanner.progress(
          sequence: seq,
          readKeys: _firstRead(readVerses),
          startDate: '2026-06-01',
          endDate: '2026-06-04',
          today: today,
        );

    test('totaux, fraction et reste', () {
      final p = at('2026-06-01', 3);
      expect(p.totalChars, 100);
      expect(p.readChars, 30);
      expect(p.totalVerses, 10);
      expect(p.readVerses, 3);
      expect(p.fraction, 0.3);
      expect(p.remainingChars, 70);
      expect(p.remainingVerses, 7);
    });

    test('jours : total, restants et numéro du jour', () {
      final p = at('2026-06-03', 0);
      expect(p.daysTotal, 4);
      expect(p.daysLeft, 2);
      expect(p.dayIndex, 3);
    });

    test('jour 1 : rien lu = dans le rythme, la part du jour lue = en avance',
        () {
      expect(at('2026-06-01', 0).pace, GoalPace.onTrack);
      expect(at('2026-06-01', 3).pace, GoalPace.ahead);
    });

    test('jour 3 : en retard, dans le rythme, en avance', () {
      // À lire : 50 avant aujourd'hui, 75 à la fin de la journée.
      expect(at('2026-06-03', 4).pace, GoalPace.behind);
      expect(at('2026-06-03', 5).pace, GoalPace.onTrack);
      expect(at('2026-06-03', 8).pace, GoalPace.ahead);
    });

    test('tout lu = terminé, même après la date de fin', () {
      expect(at('2026-06-02', 10).pace, GoalPace.done);
      expect(at('2026-06-10', 10).pace, GoalPace.done);
    });

    test('date de fin dépassée sans avoir fini : en retard', () {
      final p = at('2026-06-10', 5);
      expect(p.daysLeft, 0);
      expect(p.dayIndex, 4);
      expect(p.pace, GoalPace.behind);
    });

    test('avant la date de début : jour 1', () {
      final p = at('2026-05-30', 0);
      expect(p.dayIndex, 1);
      expect(p.pace, GoalPace.onTrack);
    });

    test('les versets lus hors de l\'objectif sont ignorés', () {
      final p = GoalPlanner.progress(
        sequence: seq,
        readKeys: {..._firstRead(2), '9_9', '2_1'},
        startDate: '2026-06-01',
        endDate: '2026-06-04',
        today: '2026-06-01',
      );
      expect(p.readVerses, 2);
      expect(p.readChars, 20);
    });
  });
}
