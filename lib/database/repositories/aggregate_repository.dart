import 'package:quran_journey/database/database_helper.dart';
import 'package:quran_journey/models/daily_aggregate.dart';

class AggregateRepository {
  final _db = DatabaseHelper.instance;

  // String _today() => DateTime.now().toIso8601String().substring(0, 10);

  Future<DailyAggregate?> getDay(String date) async {
    final db = await _db.database;
    final rows = await db.query('daily_aggregates', where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return null;
    return DailyAggregate.fromMap(rows.first);
  }

  Future<void> incrementChallengesCompleted(String date) async {
    final db = await _db.database;
    await db.execute('''
      INSERT INTO daily_aggregates (date, verses_read, challenges_completed,
        adhkar_morning, adhkar_evening, adhkar_night, streak)
      VALUES (?, 0, 1, 0, 0, 0, 0)
      ON CONFLICT(date) DO UPDATE SET challenges_completed = challenges_completed + 1
    ''', [date]);
  }

  Future<void> updateStreak(String date, int streak) async {
    final db = await _db.database;
    await db.execute('''
      INSERT INTO daily_aggregates (date, verses_read, challenges_completed,
        adhkar_morning, adhkar_evening, adhkar_night, streak)
      VALUES (?, 0, 0, 0, 0, 0, ?)
      ON CONFLICT(date) DO UPDATE SET streak = ?
    ''', [date, streak, streak]);
  }

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('daily_aggregates');
  }
}
