import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:quran_journey/database/database_helper.dart';
import 'package:quran_journey/database/repositories/goal_repository.dart';
import 'package:quran_journey/database/repositories/goal_verse_read_repository.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Ces tests utilisent une vraie base SQLite dans un dossier temporaire (jamais
// ta vraie base). Ils ont besoin de la bibliothèque système SQLite : si
// `flutter test` dit que libsqlite3 est introuvable, installe-la
// (sudo apt install libsqlite3-dev) ; ce n'est pas un problème de code.

void main() {
  late Directory tempDir;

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

  Future<Set<String>> tableNames(Database db) async {
    final rows = await db
        .rawQuery("SELECT name FROM sqlite_master WHERE type = 'table'");
    return rows.map((r) => r['name'] as String).toSet();
  }

  Future<int> count(Database db, String table) async {
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
    return rows.first['c'] as int;
  }

  // ── Migration ──────────────────────────────────────────────────────────
  group('migration v3 → v4', () {
    test('ajoute les tables des objectifs et conserve toutes les données',
        () async {
      final path = join(tempDir.path, 'migration.db');

      // 1. Une base « ancienne » (version 3) avec quelques données de lecture.
      final old = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE verse_progress (
                surah INTEGER NOT NULL,
                verse INTEGER NOT NULL,
                read INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (surah, verse)
              )''');
            await db.execute('''
              CREATE TABLE reading_log (
                id        INTEGER PRIMARY KEY AUTOINCREMENT,
                date      TEXT NOT NULL,
                surah     INTEGER NOT NULL,
                verse     INTEGER NOT NULL,
                source    TEXT NOT NULL,
                timestamp TEXT NOT NULL,
                UNIQUE(date, surah, verse)
              )''');
            await db.execute('''
              CREATE TABLE app_state (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )''');
          },
        ),
      );
      await old.insert('verse_progress', {'surah': 2, 'verse': 255, 'read': 1});
      await old.insert('reading_log', {
        'date': '2026-06-01',
        'surah': 2,
        'verse': 255,
        'source': 'free',
        'timestamp': '2026-06-01T08:00:00',
      });
      await old.insert('app_state', {'key': 'streak', 'value': '12'});
      await old.close();

      // 2. Réouverture avec le vrai code de migration de l'app.
      final db = await DatabaseHelper.instance.openAt(path);
      expect(
        await tableNames(db),
        containsAll(['goals', 'goal_verse_reads', 'goal_extracts']),
      );

      // 3. Rien n'a été perdu.
      expect(await count(db, 'verse_progress'), 1);
      expect(await count(db, 'reading_log'), 1);
      final streak = await db.query('app_state', where: "key = 'streak'");
      expect(streak.single['value'], '12');
      await db.close();

      // 4. Rouvrir une base déjà migrée ne change rien.
      final again = await DatabaseHelper.instance.openAt(path);
      expect(await count(again, 'verse_progress'), 1);
      expect(
        await tableNames(again),
        containsAll(['goals', 'goal_verse_reads', 'goal_extracts']),
      );
      await again.close();
    });

    test('une base neuve contient les tables existantes et celles des objectifs',
        () async {
      final db = await DatabaseHelper.instance
          .openAt(join(tempDir.path, 'neuve.db'));
      expect(
        await tableNames(db),
        containsAll([
          'verse_progress',
          'reading_log',
          'challenge_blocks',
          'challenge_verse_reads',
          'goals',
          'goal_verse_reads',
          'goal_extracts',
        ]),
      );
      await db.close();
    });
  });

  // ── Dépôts ─────────────────────────────────────────────────────────────
  group('GoalRepository', () {
    final repo = GoalRepository();

    setUp(() async => repo.resetAll());

    Goal sample({List<int> juz = const [12, 17, 18, 19, 20]}) => Goal(
          juz: juz,
          startDate: '2026-06-01',
          endDate: '2026-06-21',
        );

    test('sans objectif, il n\'y a pas d\'objectif actif', () async {
      expect(await repo.getActiveGoal(), isNull);
      expect(await repo.getHistory(), isEmpty);
    });

    test('un objectif enregistré est relu à l\'identique', () async {
      final id = await repo.insertGoal(sample(juz: [20, 12, 17, 18, 19]));
      final goal = await repo.getActiveGoal();

      expect(goal, isNotNull);
      expect(goal!.id, id);
      expect(goal.juz, [12, 17, 18, 19, 20]);
      expect(goal.startDate, '2026-06-01');
      expect(goal.endDate, '2026-06-21');
      expect(goal.status, GoalStatus.active);
      expect(goal.closedDate, isNull);
    });

    test('un objectif terminé quitte l\'actif et passe dans l\'historique',
        () async {
      final id = await repo.insertGoal(sample());
      await repo.setStatus(id, GoalStatus.completed, '2026-06-15');

      expect(await repo.getActiveGoal(), isNull);
      final history = await repo.getHistory();
      expect(history.length, 1);
      expect(history.first.status, GoalStatus.completed);
      expect(history.first.closedDate, '2026-06-15');
    });

    test('l\'historique commence par l\'objectif le plus récent', () async {
      final first = await repo.insertGoal(sample());
      await repo.setStatus(first, GoalStatus.expired, '2026-06-21');
      final second = await repo.insertGoal(sample(juz: [1]));
      await repo.setStatus(second, GoalStatus.abandoned, '2026-07-02');

      final history = await repo.getHistory();
      expect(history.map((g) => g.id).toList(), [second, first]);
    });

    test('extrait du jour : enregistrer, relire, remplacer, repousser la fin',
        () async {
      final id = await repo.insertGoal(sample());
      expect(await repo.getExtract(id, '2026-06-01'), isNull);

      const range = GoalExtractRange(
          startSurah: 2, startVerse: 142, endSurah: 2, endVerse: 157);
      await repo.saveExtract(id, '2026-06-01', range);
      expect(await repo.getExtract(id, '2026-06-01'), range);
      expect(await repo.getExtract(id, '2026-06-02'), isNull);

      // « Lire la suite » : seule la fin bouge.
      await repo.updateExtractEnd(id, '2026-06-01', 2, 170);
      expect(
        await repo.getExtract(id, '2026-06-01'),
        const GoalExtractRange(
            startSurah: 2, startVerse: 142, endSurah: 2, endVerse: 170),
      );

      // Enregistrer à nouveau le même jour remplace (pas de doublon).
      const other = GoalExtractRange(
          startSurah: 3, startVerse: 1, endSurah: 3, endVerse: 10);
      await repo.saveExtract(id, '2026-06-01', other);
      expect(await repo.getExtract(id, '2026-06-01'), other);
    });

    test('resetAll vide objectifs, extraits et mémoire', () async {
      final id = await repo.insertGoal(sample());
      await repo.saveExtract(
        id,
        '2026-06-01',
        const GoalExtractRange(
            startSurah: 1, startVerse: 1, endSurah: 1, endVerse: 3),
      );
      await GoalVerseReadRepository().insertRead(id, 1, 1, '2026-06-01');

      await repo.resetAll();

      expect(await repo.getActiveGoal(), isNull);
      expect(await repo.getExtract(id, '2026-06-01'), isNull);
      expect(await GoalVerseReadRepository().getReadKeys(id), isEmpty);
    });
  });

  group('GoalVerseReadRepository', () {
    final repo = GoalVerseReadRepository();

    setUp(() async => GoalRepository().resetAll());

    test('enregistrer, relire et retirer un verset', () async {
      await repo.insertRead(1, 2, 142, '2026-06-01');
      await repo.insertRead(1, 2, 143, '2026-06-01');
      expect(await repo.getReadKeys(1), {'2_142', '2_143'});

      await repo.deleteRead(1, 2, 142);
      expect(await repo.getReadKeys(1), {'2_143'});
    });

    test('la même coche deux fois ne crée pas de doublon et garde sa date',
        () async {
      await repo.insertRead(1, 2, 142, '2026-06-01');
      await repo.insertRead(1, 2, 142, '2026-06-02');

      expect(await repo.getReadKeys(1), {'2_142'});
      expect(await repo.countReadOnDate(1, '2026-06-01'), 1);
      expect(await repo.countReadOnDate(1, '2026-06-02'), 0);
    });

    test('compte les versets cochés un jour donné', () async {
      await repo.insertRead(1, 2, 142, '2026-06-01');
      await repo.insertRead(1, 2, 143, '2026-06-01');
      await repo.insertRead(1, 2, 144, '2026-06-02');

      expect(await repo.countReadOnDate(1, '2026-06-01'), 2);
      expect(await repo.countReadOnDate(1, '2026-06-02'), 1);
      expect(await repo.countReadOnDate(1, '2026-06-03'), 0);
    });

    test('chaque objectif a sa propre mémoire', () async {
      await repo.insertRead(1, 2, 142, '2026-06-01');
      await repo.insertRead(2, 2, 142, '2026-06-01');
      await repo.insertRead(2, 2, 143, '2026-06-01');

      expect(await repo.getReadKeys(1), {'2_142'});
      expect(await repo.getReadKeys(2), {'2_142', '2_143'});

      await repo.deleteByGoal(2);
      expect(await repo.getReadKeys(2), isEmpty);
      expect(await repo.getReadKeys(1), {'2_142'});
    });
  });
}
