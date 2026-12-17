import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/utils/goal_format.dart';
import 'package:quran_journey/utils/goal_planner.dart';

void main() {
  const names = {1: 'Al-Fatiha', 2: 'Al-Baqarah', 3: 'Aal-E-Imran'};

  group('extractLabel', () {
    test('une sourate : début → fin', () {
      final e = GoalExtract([
        for (var v = 142; v <= 157; v++) GoalVerse(2, v, 10),
      ]);
      expect(GoalFormat.extractLabel(e, names), 'Al-Baqarah 142 → 157');
    });

    test('un seul verset', () {
      final e = GoalExtract(const [GoalVerse(1, 7, 10)]);
      expect(GoalFormat.extractLabel(e, names), 'Al-Fatiha 7');
    });

    test('un extrait sur deux sourates', () {
      final e = GoalExtract(const [
        GoalVerse(2, 285, 10),
        GoalVerse(2, 286, 10),
        GoalVerse(3, 1, 10),
        GoalVerse(3, 2, 10),
      ]);
      expect(GoalFormat.extractLabel(e, names),
          'Al-Baqarah 285 → 286 · Aal-E-Imran 1 → 2');
    });

    test('nom de sourate inconnu : repli sur le numéro', () {
      final e = GoalExtract(const [GoalVerse(9, 1, 10), GoalVerse(9, 2, 10)]);
      expect(GoalFormat.extractLabel(e, names), 'Sourate 9 1 → 2');
    });

    test('un extrait vide donne un texte vide', () {
      expect(GoalFormat.extractLabel(GoalExtract.empty, names), '');
    });
  });

  group('juzLabel', () {
    test('un juz', () => expect(GoalFormat.juzLabel([12]), 'Juz 12'));

    test('ton dernier objectif : 12, 17, 18, 19, 20', () {
      expect(GoalFormat.juzLabel([12, 17, 18, 19, 20]), 'Juz 12, 17 à 20');
    });

    test('deux juz consécutifs restent séparés', () {
      expect(GoalFormat.juzLabel([5, 6]), 'Juz 5, 6');
    });

    test('trié et sans doublon, quel que soit l\'ordre', () {
      expect(GoalFormat.juzLabel([20, 18, 19, 18, 3]), 'Juz 3, 18 à 20');
    });

    test('plusieurs groupes', () {
      expect(GoalFormat.juzLabel([1, 2, 3, 10, 11, 12, 13, 30]),
          'Juz 1 à 3, 10 à 13, 30');
    });

    test('aucun juz', () => expect(GoalFormat.juzLabel([]), ''));
  });

  group('durées et jours restants', () {
    test('durée', () {
      expect(GoalFormat.durationLabel(1), '1 jour');
      expect(GoalFormat.durationLabel(21), '21 jours');
    });

    test('jours restants', () {
      expect(GoalFormat.daysLeftLabel(14), '14 jours restants');
      expect(GoalFormat.daysLeftLabel(1), 'Dernier jour');
      expect(GoalFormat.daysLeftLabel(0), 'Échéance dépassée');
    });

    test('rythme', () {
      expect(GoalFormat.paceLabel(GoalPace.done), 'Objectif terminé');
      expect(GoalFormat.paceLabel(GoalPace.ahead), 'En avance');
      expect(GoalFormat.paceLabel(GoalPace.onTrack), 'Dans le rythme');
      expect(GoalFormat.paceLabel(GoalPace.behind), 'En retard');
    });
  });

  group('dates et nombres', () {
    test('date', () {
      expect(GoalFormat.dateLabel('2026-06-01'), '1 juin');
      expect(GoalFormat.dateLabel('2026-12-17'), '17 déc.');
      expect(GoalFormat.dateLabel('2026-03-09T08:30:00.000'), '9 mars');
    });

    test('période', () {
      expect(GoalFormat.dateRangeLabel('2026-12-17', '2027-01-06'),
          '17 déc. → 6 janv.');
    });

    test('séparateur de milliers', () {
      expect(GoalFormat.number(999), '999');
      expect(GoalFormat.number(1234), '1\u202F234');
      expect(GoalFormat.number(1234567), '1\u202F234\u202F567');
      expect(GoalFormat.number(0), '0');
    });
  });

  group('pages par jour', () {
    test('calcul', () {
      expect(GoalFormat.pagesPerDay(5, 21), closeTo(4.76, 0.01));
      expect(GoalFormat.pagesPerDay(1, 1), 20);
      expect(GoalFormat.pagesPerDay(3, 0), 0);
    });

    test('texte avec virgule française', () {
      expect(GoalFormat.pagesLabel(100 / 21), '4,8');
      expect(GoalFormat.pagesLabel(80 / 28), '2,9');
      expect(GoalFormat.pagesLabel(5.0), '5');
      expect(GoalFormat.pagesLabel(20), '20');
      expect(GoalFormat.pagesLabel(12.4), '12');
    });
  });
}
