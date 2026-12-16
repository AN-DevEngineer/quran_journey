import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/models/juz.dart';
import 'package:quran_journey/models/surah.dart';

/// Sourate de test : Basmala (verset 0, jamais comptée) + 3 versets de
/// 10, 20 et 30 caractères.
Surah _surah(int number, Map<String, bool> progress) => Surah.fromJson({
      'surah': number,
      'name': 'S$number',
      'verses': [
        {'verse': 0, 'text': 'basmala', 'total_chars': 7},
        {'verse': 1, 'text': 'a', 'total_chars': 10},
        {'verse': 2, 'text': 'b', 'total_chars': 20},
        {'verse': 3, 'text': 'c', 'total_chars': 30},
      ],
    }, progress);

void main() {
  group('Surah', () {
    test('la Basmala (verset 0) n\'est pas comptée', () {
      final s = _surah(1, {});
      expect(s.totalVerses, 3);
      expect(s.trackableChars, 60);
    });

    test('progression en versets et en caractères', () {
      final s = _surah(1, {'s1_v1': true, 's1_v2': true});
      expect(s.readCount, 2);
      expect(s.readChars, 30);
      expect(s.charsProgress, 0.5);
      expect(s.isCompleted, isFalse);
    });

    test('sourate complète quand tous les versets numérotés sont lus', () {
      final s = _surah(1, {'s1_v1': true, 's1_v2': true, 's1_v3': true});
      expect(s.isCompleted, isTrue);
      expect(s.progress, 1.0);
    });

    test('la Basmala cochée ne compte pas comme lecture', () {
      final s = _surah(1, {'s1_v0': true});
      expect(s.readCount, 0);
      expect(s.isCompleted, isFalse);
    });
  });

  group('Juz', () {
    // Juz de test : de la sourate 1 verset 2 à la sourate 2 verset 2.
    final juz = Juz.fromJson({
      'juz_number': 1,
      'start': {'surah': 1, 'verse': 2},
      'end': {'surah': 2, 'verse': 2},
    });

    test('lecture du JSON', () {
      expect(juz.number, 1);
      expect(juz.start.surah, 1);
      expect(juz.start.verse, 2);
      expect(juz.end.surah, 2);
      expect(juz.end.verse, 2);
    });

    test('complet quand seuls les versets de la plage sont lus', () {
      // v1 de la sourate 1 (avant le début) et v3 de la sourate 2 (après la
      // fin) ne sont volontairement pas lus : ils sont hors du juz.
      final surahs = [
        _surah(1, {'s1_v2': true, 's1_v3': true}),
        _surah(2, {'s2_v1': true, 's2_v2': true}),
      ];
      expect(juz.isCompleted(surahs), isTrue);
    });

    test('incomplet si un verset de la plage manque', () {
      final surahs = [
        _surah(1, {'s1_v2': true, 's1_v3': true}),
        _surah(2, {'s2_v1': true}),
      ];
      expect(juz.isCompleted(surahs), isFalse);
    });

    test('incomplet si une sourate du juz est introuvable', () {
      final surahs = [_surah(1, {'s1_v2': true, 's1_v3': true})];
      expect(juz.isCompleted(surahs), isFalse);
    });
  });
}
