import 'package:quran_journey/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class ReadingLogRepository {
  final _db = DatabaseHelper.instance;

  /// Enregistre qu'un verset a été lu aujourd'hui (ignore si déjà enregistré)
  Future<void> recordRead(String date, int surah, int verse, String source) async {
    final db = await _db.database;
    await db.insert(
      'reading_log',
      {
        'date': date,
        'surah': surah,
        'verse': verse,
        'source': source,
        'timestamp': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Nombre de versets distincts lus un jour donné
  Future<int> getReadCountForDate(String date) async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM reading_log WHERE date = ?',
      [date],
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  /// Récupère les compteurs des 7 derniers jours (du plus ancien au plus récent)
  /// L'index 0 correspond à aujourd'hui - 6, l'index 6 à aujourd'hui.
  Future<List<int>> getLast7DaysCounts() async {
    final now = DateTime.now();
    final List<String> dates = [];
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i)).toIso8601String().substring(0, 10);
      dates.add(date);
    }
    final db = await _db.database;
    final counts = <int>[];
    for (final d in dates) {
      final result = await db.rawQuery(
        'SELECT COUNT(*) as cnt FROM reading_log WHERE date = ?',
        [d],
      );
      counts.add((result.first['cnt'] as int?) ?? 0);
    }
    return counts;
  }

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('reading_log');
  }
}