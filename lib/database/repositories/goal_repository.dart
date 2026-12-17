import 'package:quran_journey/database/database_helper.dart';
import 'package:quran_journey/models/goal.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Plage de versets de l'extrait d'un jour (début et fin inclus).
class GoalExtractRange {
  final int startSurah;
  final int startVerse;
  final int endSurah;
  final int endVerse;

  const GoalExtractRange({
    required this.startSurah,
    required this.startVerse,
    required this.endSurah,
    required this.endVerse,
  });

  @override
  bool operator ==(Object other) =>
      other is GoalExtractRange &&
      other.startSurah == startSurah &&
      other.startVerse == startVerse &&
      other.endSurah == endSurah &&
      other.endVerse == endVerse;

  @override
  int get hashCode => Object.hash(startSurah, startVerse, endSurah, endVerse);

  @override
  String toString() =>
      'GoalExtractRange($startSurah:$startVerse → $endSurah:$endVerse)';
}

class GoalRepository {
  final _db = DatabaseHelper.instance;

  // ── Objectifs ──────────────────────────────────────────────────────────

  /// Insère un objectif et retourne son id.
  Future<int> insertGoal(Goal goal) async {
    final db = await _db.database;
    return db.insert('goals', goal.toMap());
  }

  /// L'objectif en cours, ou null s'il n'y en a pas.
  Future<Goal?> getActiveGoal() async {
    final db = await _db.database;
    final rows = await db.query(
      'goals',
      where: 'status = ?',
      whereArgs: [GoalStatus.active.name],
      orderBy: 'id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : Goal.fromMap(rows.first);
  }

  /// Objectifs terminés, expirés ou abandonnés, du plus récent au plus ancien.
  Future<List<Goal>> getHistory({int limit = 30}) async {
    final db = await _db.database;
    final rows = await db.query(
      'goals',
      where: 'status != ?',
      whereArgs: [GoalStatus.active.name],
      orderBy: 'id DESC',
      limit: limit,
    );
    return rows.map(Goal.fromMap).toList();
  }

  /// Change l'état d'un objectif (ex. actif → terminé).
  Future<void> setStatus(int id, GoalStatus status, String? closedDate) async {
    final db = await _db.database;
    await db.update(
      'goals',
      {'status': status.name, 'closed_date': closedDate},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ── Extrait du jour ────────────────────────────────────────────────────

  /// L'extrait enregistré pour ce jour, ou null s'il n'a pas encore été calculé.
  Future<GoalExtractRange?> getExtract(int goalId, String date) async {
    final db = await _db.database;
    final rows = await db.query(
      'goal_extracts',
      where: 'goal_id = ? AND date = ?',
      whereArgs: [goalId, date],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return GoalExtractRange(
      startSurah: r['start_surah'] as int,
      startVerse: r['start_verse'] as int,
      endSurah: r['end_surah'] as int,
      endVerse: r['end_verse'] as int,
    );
  }

  /// Enregistre (ou remplace) l'extrait de ce jour.
  Future<void> saveExtract(
      int goalId, String date, GoalExtractRange range) async {
    final db = await _db.database;
    await db.insert(
      'goal_extracts',
      {
        'goal_id': goalId,
        'date': date,
        'start_surah': range.startSurah,
        'start_verse': range.startVerse,
        'end_surah': range.endSurah,
        'end_verse': range.endVerse,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Repousse la fin de l'extrait du jour (« Lire la suite »).
  Future<void> updateExtractEnd(
      int goalId, String date, int endSurah, int endVerse) async {
    final db = await _db.database;
    await db.update(
      'goal_extracts',
      {'end_surah': endSurah, 'end_verse': endVerse},
      where: 'goal_id = ? AND date = ?',
      whereArgs: [goalId, date],
    );
  }

  // ── Remise à zéro ──────────────────────────────────────────────────────

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('goal_extracts');
    await db.delete('goal_verse_reads');
    await db.delete('goals');
  }
}
