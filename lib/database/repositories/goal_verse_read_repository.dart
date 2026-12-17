import 'package:quran_journey/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Mémoire propre d'un objectif : les versets cochés via l'extrait du jour.
/// Même rôle que ChallengeVerseReadRepository, avec en plus la date de la
/// coche (pour savoir si tu as lu aujourd'hui, notamment pour la notification
/// de fin d'après-midi).
class GoalVerseReadRepository {
  final _db = DatabaseHelper.instance;

  /// Note qu'un verset a été coché dans cet objectif. Sans effet s'il l'est
  /// déjà (contrainte UNIQUE) : la date de la première coche est conservée.
  Future<void> insertRead(int goalId, int surah, int verse, String date) async {
    final db = await _db.database;
    await db.insert(
      'goal_verse_reads',
      {
        'goal_id': goalId,
        'surah': surah,
        'verse': verse,
        'read_date': date,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Retire un verset de la mémoire de l'objectif (décoche).
  Future<void> deleteRead(int goalId, int surah, int verse) async {
    final db = await _db.database;
    await db.delete(
      'goal_verse_reads',
      where: 'goal_id = ? AND surah = ? AND verse = ?',
      whereArgs: [goalId, surah, verse],
    );
  }

  /// Versets cochés dans cet objectif, sous forme de clés "surah_verse".
  Future<Set<String>> getReadKeys(int goalId) async {
    final db = await _db.database;
    final rows = await db.query(
      'goal_verse_reads',
      columns: ['surah', 'verse'],
      where: 'goal_id = ?',
      whereArgs: [goalId],
    );
    return rows.map((r) => '${r['surah']}_${r['verse']}').toSet();
  }

  /// Nombre de versets cochés à une date donnée dans cet objectif.
  Future<int> countReadOnDate(int goalId, String date) async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM goal_verse_reads '
      'WHERE goal_id = ? AND read_date = ?',
      [goalId, date],
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  Future<void> deleteByGoal(int goalId) async {
    final db = await _db.database;
    await db.delete('goal_verse_reads',
        where: 'goal_id = ?', whereArgs: [goalId]);
  }

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('goal_verse_reads');
  }
}
