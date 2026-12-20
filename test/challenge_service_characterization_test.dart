import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/challenge_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// TESTS DE CARACTÉRISATION du service des challenges : ils figent ce que
// l'application fait AUJOURD'HUI, sur une base SQLite temporaire (jamais ta
// vraie base), pour s'assurer que rien ne bouge par erreur quand on modifie la
// façon de choisir les challenges.
//
// Deux familles :
//  - « à conserver » : ce qui doit rester vrai avant ET après le changement
//    (limite de 5 par jour, cycle de vie d'un challenge, reprise d'un challenge
//    expiré, remise à zéro…) ;
//  - « transitoire » : ce qui est volontairement remplacé quand le choix des
//    challenges passera à un budget en caractères (taille des blocs selon la
//    moyenne). Ces tests seront alors réécrits.
//
// Si `flutter test` dit que libsqlite3 est introuvable :
//   sudo apt install libsqlite3-dev

Future<List<Map<String, dynamic>>> _loadAllSurahs() async {
  final quran =
      json.decode(await rootBundle.loadString('assets/data/quran.json')) as List;
  return [
    for (final s in quran)
      {
        'surah': s['surah'] as int,
        'name': s['name'] as String,
        'total_verses':
            (s['verses'] as List).where((v) => (v['verse'] as int) > 0).length,
      },
  ];
}

String _day(int daysAgo) => DateTime.now()
    .subtract(Duration(days: daysAgo))
    .toIso8601String()
    .substring(0, 10);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late List<Map<String, dynamic>> allSurahs;
  final service = ChallengeService();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
    await databaseFactoryFfi.setDatabasesPath(tempDir.path);
    allSurahs = await _loadAllSurahs();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await service.resetAll();
    await AppStateRepository().resetAll();
    await ReadingLogRepository().resetAll();
  });

  // ── À conserver ────────────────────────────────────────────────────────
  group('création des challenges (à conserver)', () {
    test('sans historique : les 5 premières sourates de l\'ordre, en entier',
        () async {
      const surahs = [108, 112, 103, 113, 114];
      const verses = [3, 4, 3, 5, 6];
      for (var i = 0; i < 5; i++) {
        final c = await service.createChallenge(allSurahs: allSurahs);
        expect(c, isNotNull, reason: 'challenge ${i + 1}');
        expect(c!.surahNumber, surahs[i]);
        expect(c.partStart, 1);
        expect(c.partEnd, verses[i]);
      }
    });

    test('limite de 5 challenges par jour', () async {
      for (var i = 0; i < 5; i++) {
        expect(await service.createChallenge(allSurahs: allSurahs), isNotNull);
      }
      expect(await service.canDoMoreToday, isFalse);
      expect(await service.todayCount, 5);
      expect(await service.createChallenge(allSurahs: allSurahs), isNull);
      expect(await service.todayCount, 5); // rien n'a été créé
    });

    test('chaque création incrémente le compteur du jour', () async {
      expect(await service.todayCount, 0);
      await service.createChallenge(allSurahs: allSurahs);
      expect(await service.todayCount, 1);
      await service.createChallenge(allSurahs: allSurahs);
      expect(await service.todayCount, 2);
      expect(await service.canDoMoreToday, isTrue);
    });

    test('le challenge créé devient le challenge actif', () async {
      final c = (await service.createChallenge(allSurahs: allSurahs))!;

      expect(await service.activeBlockId, c.blockId);
      final active = await service.getActiveChallenge(allSurahs);
      expect(active, isNotNull);
      expect(active!.surahNumber, c.surahNumber);
      expect(active.partStart, c.partStart);
      expect(active.partEnd, c.partEnd);
    });

    test('une sourate déjà proposée n\'est pas reproposée', () async {
      final first = (await service.createChallenge(allSurahs: allSurahs))!;
      final second = (await service.createChallenge(allSurahs: allSurahs))!;

      expect(second.surahNumber, isNot(first.surahNumber));
      expect(await service.proposedCount, 2);
    });
  });

  group('terminer un challenge (à conserver)', () {
    test('le bloc est terminé quand tous ses versets sont cochés en challenge',
        () async {
      final c = (await service.createChallenge(allSurahs: allSurahs))!; // 108 : 3 versets
      final reads = ChallengeVerseReadRepository();

      expect(await service.activeChallengeCompleted, isFalse);
      expect(await service.isTodayChallengeCompleted(), isFalse);

      await reads.insertRead(c.blockId!, 108, 1);
      await reads.insertRead(c.blockId!, 108, 2);
      expect(await service.activeChallengeCompleted, isFalse);

      await reads.insertRead(c.blockId!, 108, 3);
      expect(await service.activeChallengeCompleted, isTrue);
      expect(await service.isBlockCompleted(c.blockId!, 1, 3), isTrue);
      expect(await service.isTodayChallengeCompleted(), isTrue);
    });

    test('marquer le challenge terminé ferme le challenge actif', () async {
      await service.createChallenge(allSurahs: allSurahs);

      await service.markChallengeCompleted(108, totalVerses: 3);

      expect(await service.activeBlockId, isNull);
      final status = await service.getSurahStatus(108, allSurahs: allSurahs);
      expect(status['done'], isTrue);
      expect(status['completedCount'], 1);
    });

    test('sans challenge actif, la journée est considérée comme terminée',
        () async {
      expect(await service.activeBlockId, isNull);
      expect(await service.isTodayChallengeCompleted(), isTrue);
    });
  });

  group('challenge expiré (à conserver)', () {
    test('un challenge proposé aujourd\'hui n\'est pas expiré', () async {
      await service.createChallenge(allSurahs: allSurahs);
      expect(await service.getExpiredChallenge(), isNull);
    });

    test('un challenge non terminé proposé un autre jour est repris, une seule fois',
        () async {
      final c = (await service.createChallenge(allSurahs: allSurahs))!;
      await ChallengeBlockRepository().updateProposedDate(c.blockId!, '2020-01-01');

      expect(await service.getExpiredChallenge(), c.blockId);
      final before = await service.todayCount;

      await service.resumeExpiredChallenge(c.blockId!);

      expect(await service.todayCount, before + 1); // compté dans les 5 du jour
      expect(await service.activeBlockId, c.blockId);
      expect(await service.getExpiredChallenge(), isNull); // plus expiré
    });

    test('un challenge terminé n\'est jamais expiré', () async {
      final c = (await service.createChallenge(allSurahs: allSurahs))!;
      final blocks = ChallengeBlockRepository();
      await blocks.updateProposedDate(c.blockId!, '2020-01-01');
      await blocks.markCompleted(c.blockId!, '2020-01-01');

      expect(await service.getExpiredChallenge(), isNull);
    });
  });

  group('statut des sourates (à conserver)', () {
    test('une sourate jamais proposée', () async {
      final status = await service.getSurahStatus(67, allSurahs: allSurahs);
      expect(status['proposed'], isFalse);
      expect(status['done'], isFalse);
      expect(status['proposedCount'], 0);
    });

    test('une sourate courte proposée : 1 bloc proposé sur 1', () async {
      await service.createChallenge(allSurahs: allSurahs); // 108
      final status = await service.getSurahStatus(108, allSurahs: allSurahs);

      expect(status['proposed'], isTrue);
      expect(status['proposedCount'], 1);
      expect(status['totalBlocks'], 1);
      expect(status['done'], isFalse);
    });
  });

  group('remise à zéro (à conserver)', () {
    test('resetAll vide les blocs, le challenge actif et le compteur', () async {
      await service.createChallenge(allSurahs: allSurahs);
      await service.createChallenge(allSurahs: allSurahs);

      await service.resetAll();

      expect(await service.proposedCount, 0);
      expect(await service.activeBlockId, isNull);
      expect(await service.todayCount, 0);
      expect(await service.canDoMoreToday, isTrue);
    });
  });

  // ── Transitoire : remplacé quand les challenges passeront au budget ────
  group('taille des blocs selon la moyenne (comportement actuel, transitoire)',
      () {
    test('sans lecture récente, Al-Mulk (30 versets) est coupée en 3 blocs',
        () async {
      final status = await service.getSurahStatus(67, allSurahs: allSurahs);
      expect(status['totalBlocks'], 3);
    });

    test('avec 60 versets lus par jour, Al-Mulk reste entière', () async {
      final log = ReadingLogRepository();
      for (var i = 0; i < 6; i++) {
        for (var v = 1; v <= 60; v++) {
          await log.recordRead(_day(i), 2, v, 'free');
        }
      }

      final status = await service.getSurahStatus(67, allSurahs: allSurahs);
      expect(status['totalBlocks'], 1);
    });
  });
}
