import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/models/read_verse.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/reading_average.dart';

// Moyenne de lecture en caractères (logique pure).
// Sourates de test : 1 = [10, 20, 30] (60 caractères), 2 = [100, 200] (300).

const _surahs = <int, ChallengeSurah>{
  1: ChallengeSurah(1, [10, 20, 30]),
  2: ChallengeSurah(2, [100, 200]),
};

const _today = '2026-12-20';

double _avg(List<ReadVerse> reads, {String today = _today}) =>
    ReadingAverage.charsPerDay(reads: reads, surahs: _surahs, today: today);

void main() {
  group('fenêtre', () {
    test('les 7 jours qui précèdent aujourd\'hui, du plus ancien au plus récent',
        () {
      expect(ReadingAverage.windowDates('2026-12-20'), [
        '2026-12-13', '2026-12-14', '2026-12-15', '2026-12-16',
        '2026-12-17', '2026-12-18', '2026-12-19',
      ]);
    });

    test('aujourd\'hui n\'en fait pas partie', () {
      expect(ReadingAverage.windowDates(_today), isNot(contains(_today)));
      expect(ReadingAverage.windowDates(_today).length, 7);
    });

    test('passage de mois, d\'année et année bissextile', () {
      expect(ReadingAverage.windowDates('2026-12-03').first, '2026-11-26');
      expect(ReadingAverage.windowDates('2026-12-03').last, '2026-12-02');
      expect(ReadingAverage.windowDates('2027-01-03').first, '2026-12-27');
      expect(ReadingAverage.windowDates('2027-01-03').last, '2027-01-02');
      final leap = ReadingAverage.windowDates('2028-03-02');
      expect(leap.first, '2028-02-24');
      expect(leap, contains('2028-02-29'));
    });

    test('le changement d\'heure ne fausse pas la fenêtre', () {
      // Le passage à l'heure d'été en Europe a lieu le 29 mars 2026.
      final w = ReadingAverage.windowDates('2026-03-30');
      expect(w.first, '2026-03-23');
      expect(w.last, '2026-03-29');
      expect(w.length, 7);
    });
  });

  group('moyenne en caractères par jour', () {
    test('aucune lecture : 0', () {
      expect(_avg([]), 0);
    });

    test('les jours sans lecture comptent : la somme est toujours divisée par 7',
        () {
      // 60 caractères lus un seul jour sur les 7.
      expect(
        _avg([
          const ReadVerse('2026-12-19', 1, 1), // 10
          const ReadVerse('2026-12-19', 1, 2), // 20
          const ReadVerse('2026-12-19', 1, 3), // 30
        ]),
        60 / 7,
      );
    });

    test('les lectures de plusieurs jours s\'additionnent', () {
      expect(
        _avg([
          const ReadVerse('2026-12-19', 1, 1), // 10
          const ReadVerse('2026-12-19', 1, 2), // 20
          const ReadVerse('2026-12-19', 1, 3), // 30
          const ReadVerse('2026-12-18', 2, 1), // 100
        ]),
        160 / 7,
      );
    });

    test('les caractères de chaque verset sont ceux de la sourate', () {
      expect(_avg([const ReadVerse('2026-12-19', 2, 2)]), 200 / 7);
    });

    test('aujourd\'hui n\'est pas compté', () {
      final before = _avg([const ReadVerse('2026-12-19', 2, 1)]);
      final withToday = _avg([
        const ReadVerse('2026-12-19', 2, 1),
        const ReadVerse(_today, 2, 2),
      ]);
      expect(withToday, before);
    });

    test('le 7e jour avant aujourd\'hui compte, le 8e non', () {
      expect(_avg([const ReadVerse('2026-12-13', 2, 1)]), 100 / 7);
      expect(_avg([const ReadVerse('2026-12-12', 2, 1)]), 0);
    });

    test('les versets inconnus sont ignorés', () {
      expect(
        _avg([
          const ReadVerse('2026-12-19', 99, 1), // sourate inconnue
          const ReadVerse('2026-12-19', 1, 0), // Basmala : pas un verset numéroté
          const ReadVerse('2026-12-19', 1, 4), // hors sourate
          const ReadVerse('2026-12-19', 1, 1), // seul celui-ci compte
        ]),
        10 / 7,
      );
    });
  });
}
