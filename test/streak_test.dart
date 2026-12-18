import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_journey/database/repositories/app_state_repository.dart';
import 'package:quran_journey/database/repositories/reading_log_repository.dart';
import 'package:quran_journey/database/repositories/verse_repository.dart';
import 'package:quran_journey/providers/progress_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Tests du streak sur une base SQLite temporaire (jamais ta vraie base).
// Si `flutter test` dit que libsqlite3 est introuvable :
//   sudo apt install libsqlite3-dev

/// Date « AAAA-MM-JJ » d'il y a [daysAgo] jours (0 = aujourd'hui).
String _day(int daysAgo) => DateTime.now()
    .subtract(Duration(days: daysAgo))
    .toIso8601String()
    .substring(0, 10);

void main() {
  late Directory tempDir;
  final state = AppStateRepository();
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

  setUp(() async {
    await state.resetAll();
    await log.resetAll();
    await VerseRepository().resetAllProgress();
  });

  /// Prépare un streak enregistré : [streak] jours, record [record], dernière
  /// lecture il y a [lastReadDaysAgo] jours.
  Future<void> seed({
    required int streak,
    required int record,
    required int lastReadDaysAgo,
  }) async {
    await state.setInt('streak', streak);
    await state.setInt('streak_record', record);
    await state.set('last_read_day', _day(lastReadDaysAgo));
  }

  /// Un conteneur neuf : le provider charge l'état au premier accès.
  ProviderContainer newContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  group('au chargement', () {
    test('lecture d\'hier : le streak est conservé', () async {
      await seed(streak: 5, record: 9, lastReadDaysAgo: 1);
      final s = await newContainer().read(progressProvider.future);

      expect(s.currentStreak, 5);
      expect(s.recordStreak, 9);
    });

    test('lecture d\'aujourd\'hui : le streak est conservé', () async {
      await seed(streak: 5, record: 9, lastReadDaysAgo: 0);
      final s = await newContainer().read(progressProvider.future);

      expect(s.currentStreak, 5);
    });

    test('après un jour manqué, le streak affiché est déjà à 0 (record conservé)',
        () async {
      // Dernière lecture il y a 3 jours : le streak de 5 est rompu.
      await seed(streak: 5, record: 9, lastReadDaysAgo: 3);
      final s = await newContainer().read(progressProvider.future);

      // Avant la correction, l'ancienne valeur (5) s'affichait ici.
      expect(s.currentStreak, 0);
      expect(s.recordStreak, 9);
      expect(await state.getInt('streak'), 0);
    });

    test('un seul jour manqué (avant-hier) rompt aussi le streak', () async {
      await seed(streak: 5, record: 9, lastReadDaysAgo: 2);
      final s = await newContainer().read(progressProvider.future);

      expect(s.currentStreak, 0);
    });

    test('aucune lecture enregistrée : streak à 0', () async {
      final s = await newContainer().read(progressProvider.future);

      expect(s.currentStreak, 0);
      expect(s.readToday, isFalse);
    });
  });

  group('en lisant', () {
    test('premier verset du jour après une pause : le streak repart à 1',
        () async {
      await seed(streak: 5, record: 9, lastReadDaysAgo: 3);
      final container = newContainer();
      await container.read(progressProvider.future);

      await container.read(progressProvider.notifier).toggle(2, 255);
      final s = await container.read(progressProvider.future);

      expect(s.currentStreak, 1);
      expect(s.recordStreak, 9);
      expect(s.readToday, isTrue);
    });

    test('lu hier puis aujourd\'hui : le streak augmente et le record suit',
        () async {
      await seed(streak: 4, record: 4, lastReadDaysAgo: 1);
      await log.recordRead(_day(1), 2, 1, 'free');
      final container = newContainer();
      await container.read(progressProvider.future);

      await container.read(progressProvider.notifier).toggle(2, 255);
      final s = await container.read(progressProvider.future);

      expect(s.currentStreak, 5);
      expect(s.recordStreak, 5);
    });

    test('plusieurs versets le même jour : le streak n\'augmente qu\'une fois',
        () async {
      await seed(streak: 4, record: 4, lastReadDaysAgo: 1);
      await log.recordRead(_day(1), 2, 1, 'free');
      final container = newContainer();
      await container.read(progressProvider.future);
      final progress = container.read(progressProvider.notifier);

      await progress.toggle(2, 255);
      await progress.toggle(2, 256);
      await progress.toggle(2, 257);
      final s = await container.read(progressProvider.future);

      expect(s.currentStreak, 5);
    });
  });
}
