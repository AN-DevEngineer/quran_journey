import 'package:sqflite/sqflite.dart';
import 'package:quran_journey/database/database_helper.dart';

class VerseRepository {
  final _db = DatabaseHelper.instance;

  Future<Map<String, bool>> getAllProgress() async {
    final db = await _db.database;
    final rows = await db.query('verse_progress');
    final map = <String, bool>{};
    for (final row in rows) {
      final key = 's${row['surah']}_v${row['verse']}';
      map[key] = (row['read'] as int) == 1;
    }
    return map;
  }

  Future<bool> isVerseRead(int surah, int verse) async {
    final db = await _db.database;
    final result = await db.query(
      'verse_progress',
      columns: ['read'],
      where: 'surah = ? AND verse = ?',
      whereArgs: [surah, verse],
    );
    if (result.isEmpty) return false;
    return (result.first['read'] as int) == 1;
  }

  Future<void> setVerseRead(int surah, int verse, bool read) async {
    final db = await _db.database;
    await db.insert(
      'verse_progress',
      {'surah': surah, 'verse': verse, 'read': read ? 1 : 0},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setVersesUnread(int surah, List<int> verses) async {
    final db = await _db.database;
    final batch = db.batch();
    for (final v in verses) {
      batch.insert(
        'verse_progress',
        {'surah': surah, 'verse': v, 'read': 0},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> resetAllProgress() async {
    final db = await _db.database;
    await db.delete('verse_progress');
  }

  Future<void> insertEvent({
    required int surah,
    required int verse,
    required bool read,
    required String source,
  }) async {
    final db = await _db.database;
    await db.insert('verse_events', {
      'timestamp': DateTime.now().toIso8601String(),
      'surah': surah,
      'verse': verse,
      'read': read ? 1 : 0,
      'source': source,
    });
  }

  Future<int> getTotalRead() async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM verse_progress WHERE read = 1',
    );
    return (result.first['count'] as int?) ?? 0;
  }
}
