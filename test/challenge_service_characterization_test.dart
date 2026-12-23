import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/challenge_verse_read_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// TESTS DE CARACTÉRISATION du service des challenges : ce qui doit rester vrai
// quelle que soit la façon de choisir les challenges (limite de 5 par jour,
// cycle de vie d'un challenge, reprise d'un challenge expiré, remise à zéro…),
// sur une base SQLite temporaire (jamais ta vraie base). Le choix par budget est
// testé dans challenge_service_budget_test.dart.
//
// Si `flutter test` dit que libsqlite3 est introuvable :
//   sudo apt install libsqlite3-dev

Future<ChallengeCatalog> _loadCatalog() async {
  final quran =
      json.decode(await rootBundle.loadString('assets/data/quran.json')) as List;
  final surahs = <int, ChallengeSurah>{};
  final names = <int, String>{};
  for (final s in quran) {
    final n = s['surah'] as int;
    final verses = (s['verses'] as List)
        .where((v) => (v['verse'] as int) > 0)
        .toList()
      ..sort((a, b) => (a['verse'] as int).compareTo(b['verse'] as int));
    surahs[n] = ChallengeSurah(n, [for (final v in verses) v['total_chars'] as int]);
    names[n] = s['name'] as String;
  }
  return ChallengeCatalog(surahs: surahs, names: names);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late ChallengeCatalog catalog;
  final service = ChallengeService();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
    await databaseFactoryFfi.setDatabasesPath(tempDir.path);
    catalog = await _loadCatalog();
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
        final c = await service.createChallenge(catalog: catalog);
        expect(c, isNotNull, reason: 'challenge ${i + 1}');
        expect(c!.surahNumber, surahs[i]);
        expect(c.partStart, 1);
        expect(c.partEnd, verses[i]);
      }
    });

    test('limite de 5 challenges par jour', () async {
      for (var i = 0; i < 5; i++) {
        expect(await service.createChallenge(catalog: catalog), isNotNull);
      }
      expect(await service.canDoMoreToday, isFalse);
      expect(await service.todayCount, 5);
      expect(await service.createChallenge(catalog: catalog), isNull);
      expect(await service.todayCount, 5); // rien n'a été créé
    });

    test('chaque création incrémente le compteur du jour', () async {
      expect(await service.todayCount, 0);
      await service.createChallenge(catalog: catalog);
      expect(await service.todayCount, 1);
      await service.createChallenge(catalog: catalog);
      expect(await service.todayCount, 2);
      expect(await service.canDoMoreToday, isTrue);
    });

    test('le challenge créé devient le challenge actif', () async {
      final c = (await service.createChallenge(catalog: catalog))!;

      expect(await service.activeBlockId, c.blockId);
      final active = await service.getActiveChallenge(catalog);
      expect(active, isNotNull);
      expect(active!.surahNumber, c.surahNumber);
      expect(active.partStart, c.partStart);
      expect(active.partEnd, c.partEnd);
    });

    test('une sourate déjà proposée n\'est pas reproposée', () async {
      final first = (await service.createChallenge(catalog: catalog))!;
      final second = (await service.createChallenge(catalog: catalog))!;

      expect(second.surahNumber, isNot(first.surahNumber));
      expect(await service.proposedSurahCount(catalog), 2);
    });
  });

  group('terminer un challenge (à conserver)', () {
    test('le bloc est terminé quand tous ses versets sont cochés en challenge',
        () async {
      final c = (await service.createChallenge(catalog: catalog))!; // 108 : 3 versets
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
      await service.createChallenge(catalog: catalog);

      await service.markChallengeCompleted(108, totalVerses: 3);

      expect(await service.activeBlockId, isNull);
      final status = await service.getSurahStatus(108, catalog: catalog);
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
      await service.createChallenge(catalog: catalog);
      expect(await service.getExpiredChallenge(), isNull);
    });

    test('un challenge non terminé proposé un autre jour est repris, une seule fois',
        () async {
      final c = (await service.createChallenge(catalog: catalog))!;
      await ChallengeBlockRepository().updateProposedDate(c.blockId!, '2020-01-01');

      expect(await service.getExpiredChallenge(), c.blockId);
      final before = await service.todayCount;

      await service.resumeExpiredChallenge(c.blockId!);

      expect(await service.todayCount, before + 1); // compté dans les 5 du jour
      expect(await service.activeBlockId, c.blockId);
      expect(await service.getExpiredChallenge(), isNull); // plus expiré
    });

    test('un challenge terminé n\'est jamais expiré', () async {
      final c = (await service.createChallenge(catalog: catalog))!;
      final blocks = ChallengeBlockRepository();
      await blocks.updateProposedDate(c.blockId!, '2020-01-01');
      await blocks.markCompleted(c.blockId!, '2020-01-01');

      expect(await service.getExpiredChallenge(), isNull);
    });
  });

  group('statut des sourates (à conserver)', () {
    test('une sourate jamais proposée', () async {
      final status = await service.getSurahStatus(67, catalog: catalog);
      expect(status['proposed'], isFalse);
      expect(status['done'], isFalse);
      expect(status['proposedCount'], 0);
    });

    test('une sourate courte proposée : tous ses versets sont proposés', () async {
      await service.createChallenge(catalog: catalog); // 108
      final status = await service.getSurahStatus(108, catalog: catalog);

      expect(status['proposed'], isTrue);
      expect(status['coveredVerses'], 3);
      expect(status['totalVerses'], 3);
      expect(status['proposedCount'], 1);
      expect(status['done'], isFalse);
    });
  });

  group('remise à zéro (à conserver)', () {
    test('resetAll vide les blocs, le challenge actif et le compteur', () async {
      await service.createChallenge(catalog: catalog);
      await service.createChallenge(catalog: catalog);

      await service.resetAll();

      expect(await service.proposedSurahCount(catalog), 0);
      expect(await service.activeBlockId, isNull);
      expect(await service.todayCount, 0);
      expect(await service.canDoMoreToday, isTrue);
    });
  });
}
