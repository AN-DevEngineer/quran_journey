import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/models/read_verse.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Lecture du journal et moyenne en caractères, sur une base SQLite temporaire
// (jamais ta vraie base). Si `flutter test` dit que libsqlite3 est introuvable :
//   sudo apt install libsqlite3-dev

const _surahs = <int, ChallengeSurah>{
  1: ChallengeSurah(1, [10, 20, 30]),
  2: ChallengeSurah(2, [100, 200]),
};

// Le jeudi 20 décembre 2026, en milieu de matinée : la fenêtre est donc du
// 13 au 19 décembre.
final _now = DateTime(2026, 12, 20, 10, 30);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  final log = ReadingLogRepository();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
    await databaseFactoryFfi.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async => log.resetAll());

  group('getReadVersesBetween', () {
    setUp(() async {
      await log.recordRead('2026-12-10', 1, 1, 'free');
      await log.recordRead('2026-12-12', 2, 5, 'free');
      await log.recordRead('2026-12-12', 1, 3, 'challenge');
      await log.recordRead('2026-12-14', 3, 1, 'goal');
      await log.recordRead('2026-12-20', 1, 1, 'free');
    });

    test('bornes comprises, triés par date, sourate puis verset', () async {
      expect(await log.getReadVersesBetween('2026-12-12', '2026-12-14'), [
        const ReadVerse('2026-12-12', 1, 3),
        const ReadVerse('2026-12-12', 2, 5),
        const ReadVerse('2026-12-14', 3, 1),
      ]);
    });

    test('quelle que soit la source de la lecture', () async {
      final reads = await log.getReadVersesBetween('2026-12-01', '2026-12-31');
      expect(reads.length, 5);
    });

    test('une période sans lecture donne une liste vide', () async {
      expect(await log.getReadVersesBetween('2026-12-15', '2026-12-19'), isEmpty);
    });

    test('un verset lu deux fois le même jour n\'apparaît qu\'une fois', () async {
      await log.recordRead('2026-12-12', 2, 5, 'challenge');
      final reads = await log.getReadVersesBetween('2026-12-12', '2026-12-12');
      expect(reads.where((r) => r.surah == 2 && r.verse == 5).length, 1);
    });
  });

  group('ChallengeService.averageCharsLastWeek', () {
    final service = ChallengeService();

    test('sans lecture : 0', () async {
      expect(await service.averageCharsLastWeek(_surahs, now: _now), 0);
    });

    test('moyenne des 7 jours avant aujourd\'hui, en caractères', () async {
      await log.recordRead('2026-12-19', 2, 1, 'free'); // 100, hier
      await log.recordRead('2026-12-14', 1, 3, 'free'); // 30, dans la fenêtre
      await log.recordRead('2026-12-20', 2, 2, 'free'); // 200, aujourd'hui : exclu
      await log.recordRead('2026-12-12', 1, 1, 'free'); // 10, 8 jours avant : exclu

      expect(await service.averageCharsLastWeek(_surahs, now: _now), (100 + 30) / 7);
    });

    test('compte toutes les sources de lecture', () async {
      await log.recordRead('2026-12-19', 1, 1, 'free'); // 10
      await log.recordRead('2026-12-19', 1, 2, 'challenge'); // 20
      await log.recordRead('2026-12-18', 1, 3, 'goal'); // 30

      expect(await service.averageCharsLastWeek(_surahs, now: _now), 60 / 7);
    });

    test('sur le vrai Coran : l\'ayat al-Kursi lue hier', () async {
      final quran =
          json.decode(await rootBundle.loadString('assets/data/quran.json'))
              as List;
      final surahs = <int, ChallengeSurah>{
        for (final s in quran)
          s['surah'] as int: ChallengeSurah(s['surah'] as int, [
            for (final v in ((s['verses'] as List)
                .where((v) => (v['verse'] as int) > 0)
                .toList()
              ..sort((a, b) => (a['verse'] as int).compareTo(b['verse'] as int))))
              v['total_chars'] as int,
          ]),
      };
      await log.recordRead('2026-12-19', 2, 255, 'free');

      final avg = await service.averageCharsLastWeek(surahs, now: _now);
      expect(avg, surahs[2]!.verseChars[254] / 7);
      expect(avg, greaterThan(0));
    });
  });
}
