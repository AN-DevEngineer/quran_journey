import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/challenge_block_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/utils/challenge_catalog.dart';
import 'package:quran_journey/utils/challenge_planner.dart';
import 'package:quran_journey/utils/challenge_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Les challenges choisis par budget, jour après jour, avec le service réel sur
// une base SQLite temporaire (jamais ta vraie base) et une horloge simulée.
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
  late List<int> order;
  late DateTime now;
  final service = ChallengeService();
  final blocks = ChallengeBlockRepository();
  final log = ReadingLogRepository();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('quran_journey_test_');
    await databaseFactoryFfi.setDatabasesPath(tempDir.path);
    catalog = await _loadCatalog();
    order =
        (json.decode(await rootBundle.loadString('assets/data/surah_order.json'))
                as List)
            .cast<int>();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    now = DateTime(2026, 12, 20, 9, 0);
    ChallengeService.clock = () => now;
    await service.resetAll();
    await AppStateRepository().resetAll();
    await log.resetAll();
  });

  tearDown(() => ChallengeService.clock = DateTime.now);

  void nextDay() => now = now.add(const Duration(days: 1));

  /// Crée des challenges tant que le service l'accepte.
  Future<List<ActiveChallenge>> createAll() async {
    final created = <ActiveChallenge>[];
    while (true) {
      final c = await service.createChallenge(catalog: catalog);
      if (c == null) return created;
      created.add(c);
    }
  }

  /// Marque comme déjà proposées toutes les sourates, sauf [except].
  Future<void> coverAllBut(int? except) async {
    for (final n in order) {
      if (n == except) continue;
      await blocks.insertBlock(n, 1, catalog.versesOf(n), '2026-01-01');
    }
  }

  /// Toute Al-Baqarah lue un jour donné (57 140 caractères).
  Future<void> readBaqarah(String date) async {
    for (var v = 1; v <= catalog.versesOf(2); v++) {
      await log.recordRead(date, 2, v, 'free');
    }
  }

  group('lecteur au minimum', () {
    test('jour 1 : les 5 premières sourates, budget de 659 caractères', () async {
      expect(await service.dailyBudget(catalog), 659);

      final day = await createAll();

      expect(day.map((c) => c.surahNumber).toList(), [108, 112, 103, 113, 114]);
      expect(await service.canCreateMore(catalog), isFalse);
      expect(await service.proposedSurahCount(catalog), 5);
    });

    test('jour 2 : le budget arrête la journée avant le 5e challenge', () async {
      await createAll();
      nextDay();

      final day = await createAll();

      expect(day.map((c) => c.surahNumber).toList(), [106, 110, 111, 105]);
      expect(await service.todayCount, 4);
      expect(await service.canDoMoreToday, isTrue); // moins de 5...
      expect(await service.canCreateMore(catalog), isFalse); // ...mais budget épuisé
      expect(await service.createChallenge(catalog: catalog), isNull);
    });
  });

  group('lecteur actif', () {
    test('une moyenne plus grande donne un budget plus grand et 5 challenges',
        () async {
      await readBaqarah('2026-12-19');
      expect(await service.dailyBudget(catalog), 8163); // 57 140 / 7

      await createAll();
      nextDay();
      final day = await createAll();

      expect(day.map((c) => c.surahNumber).toList(), [106, 110, 111, 105, 109]);
    });
  });

  group('sourate longue', () {
    test('coupée au budget, puis reprise au verset suivant le lendemain',
        () async {
      await coverAllBut(2);

      final first = (await service.createChallenge(catalog: catalog))!;
      expect((first.surahNumber, first.partStart, first.partEnd), (2, 1, 8));
      expect(await service.createChallenge(catalog: catalog), isNull); // budget

      nextDay();
      final next = (await service.createChallenge(catalog: catalog))!;
      expect((next.surahNumber, next.partStart, next.partEnd), (2, 9, 14));
    });

    test('au budget maximal, un bloc ne dépasse jamais 15 000 caractères',
        () async {
      await readBaqarah('2026-12-18');
      await readBaqarah('2026-12-19');
      expect(await service.dailyBudget(catalog), 15000);
      await coverAllBut(2);

      final first = (await service.createChallenge(catalog: catalog))!;
      expect((first.partStart, first.partEnd), (1, 94));
      expect(catalog.charsOf(2, 1, 94), lessThanOrEqualTo(15000));
      expect(await service.createChallenge(catalog: catalog), isNull);

      nextDay();
      final next = (await service.createChallenge(catalog: catalog))!;
      expect((next.partStart, next.partEnd), (95, 176));
    });

    test('statut en versets, puis terminé', () async {
      await coverAllBut(2);
      final c = (await service.createChallenge(catalog: catalog))!;

      var status = await service.getSurahStatus(2, catalog: catalog);
      expect(status['coveredVerses'], 8);
      expect(status['totalVerses'], 286);
      expect(status['completedVerses'], 0);
      expect(status['done'], isFalse);

      await service.markChallengeCompleted(2, totalVerses: c.partEnd!);
      status = await service.getSurahStatus(2, catalog: catalog);
      expect(status['completedVerses'], 8);
      expect(status['done'], isFalse); // il reste 278 versets
      expect(await service.proposedSurahCount(catalog), 113); // Al-Baqarah partielle
    });
  });

  group('cycle en cours et fin de cycle', () {
    test('les anciens blocs sont pris en compte : reprise après les versets couverts',
        () async {
      await coverAllBut(67);
      await blocks.insertBlock(67, 1, 10, '2026-01-01');
      await blocks.insertBlock(67, 11, 20, '2026-01-01');

      final c = (await service.createChallenge(catalog: catalog))!;

      expect((c.surahNumber, c.partStart, c.partEnd), (67, 21, 30));
    });

    test('toutes les sourates proposées : remise à zéro puis nouveau cycle',
        () async {
      await coverAllBut(null);
      expect(await service.proposedSurahCount(catalog), 114);
      expect(await service.canCreateMore(catalog), isTrue);

      expect(await service.createChallenge(catalog: catalog), isNull);
      expect(await service.proposedSurahCount(catalog), 0);

      final c = (await service.createChallenge(catalog: catalog))!;
      expect(c.surahNumber, 108);
    });
  });
}
