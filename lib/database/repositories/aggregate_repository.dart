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

  Future<void> incrementVersesRead(String date) async {
    final db = await _db.database;
    await db.execute('''
      INSERT INTO daily_aggregates (date, verses_read, challenges_completed,
        adhkar_morning, adhkar_evening, adhkar_night, streak)
      VALUES (?, 1, 0, 0, 0, 0, 0)
      ON CONFLICT(date) DO UPDATE SET verses_read = verses_read + 1
    ''', [date]);
  }

  Future<void> decrementVersesRead(String date) async {
    final db = await _db.database;
    await db.execute('''
      UPDATE daily_aggregates SET verses_read = MAX(0, verses_read - 1) WHERE date = ?
    ''', [date]);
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

  Future<void> setAdhkarDone(String date, String moment) async {
    final db = await _db.database;
    final col = 'adhkar_$moment';

    // 1. Essayer de mettre à jour la ligne existante
    final updated = await db.update(
      'daily_aggregates',
      {col: 1},
      where: 'date = ?',
      whereArgs: [date],
    );

    // 2. Si aucune ligne n'existe, en créer une avec la colonne à 1
    if (updated == 0) {
      await db.insert('daily_aggregates', {
        'date': date,
        'verses_read': 0,
        'challenges_completed': 0,
        'adhkar_morning': moment == 'morning' ? 1 : 0,
        'adhkar_evening': moment == 'evening' ? 1 : 0,
        'adhkar_night': moment == 'night' ? 1 : 0,
        'streak': 0,
      });
    }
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

  Future<List<DailyAggregate>> getLast7Days() async {
    final db = await _db.database;
    final dates = List.generate(7, (i) {
      final d = DateTime.now().subtract(Duration(days: 6 - i));
      return d.toIso8601String().substring(0, 10);
    });
    final result = <DailyAggregate>[];
    for (final date in dates) {
      final rows = await db.query('daily_aggregates', where: 'date = ?', whereArgs: [date]);
      result.add(rows.isNotEmpty ? DailyAggregate.fromMap(rows.first) : DailyAggregate(date: date));
    }
    return result;
  }

  Future<bool> isAdhkarDoneForMoment(String date, String moment) async {
    final db = await _db.database;
    final col = 'adhkar_$moment';
    final rows = await db.query('daily_aggregates',
        columns: [col], where: 'date = ?', whereArgs: [date]);
    if (rows.isEmpty) return false;
    return (rows.first[col] as int?) == 1;
  }

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('daily_aggregates');
  }
}
