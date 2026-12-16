import 'package:quran_journey/database/database_helper.dart';

class ChallengeRepository {
  final _db = DatabaseHelper.instance;

  Future<void> insertCreated({required int surah, int? partStart, int? partEnd}) async {
    final db = await _db.database;
    await db.insert('challenge_events', {
      'timestamp': DateTime.now().toIso8601String(),
      'surah': surah,
      'part_start': partStart,
      'part_end': partEnd,
      'completed': 0,
      'duration_seconds': null,
    });
  }

  Future<void> insertCompleted({
    required int surah,
    int? partStart,
    int? partEnd,
    int? durationSeconds,
  }) async {
    final db = await _db.database;
    await db.insert('challenge_events', {
      'timestamp': DateTime.now().toIso8601String(),
      'surah': surah,
      'part_start': partStart,
      'part_end': partEnd,
      'completed': 1,
      'duration_seconds': durationSeconds,
    });
  }

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('challenge_events');
  }
}
