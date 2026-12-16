import 'package:quran_journey/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class ChallengeBlock {
  final int? id;
  final int surah;
  final int startVerse;
  final int endVerse;
  final String? proposedDate;
  final bool completed;
  final String? completedDate;

  const ChallengeBlock({
    this.id,
    required this.surah,
    required this.startVerse,
    required this.endVerse,
    this.proposedDate,
    this.completed = false,
    this.completedDate,
  });

  factory ChallengeBlock.fromMap(Map<String, dynamic> map) => ChallengeBlock(
        id: map['id'] as int?,
        surah: map['surah'] as int,
        startVerse: map['start_verse'] as int,
        endVerse: map['end_verse'] as int,
        proposedDate: map['proposed_date'] as String?,
        completed: (map['completed'] as int) == 1,
        completedDate: map['completed_date'] as String?,
      );

  /// Clé unique pour identifier un bloc indépendamment de son id.
  String get key => '${surah}_${startVerse}_$endVerse';
}

class ChallengeBlockRepository {
  final _db = DatabaseHelper.instance;

  /// Insère un bloc et retourne son id.
  Future<int> insertBlock(int surah, int start, int end, String proposedDate) async {
    final db = await _db.database;
    return await db.insert(
      'challenge_blocks',
      {
        'surah': surah,
        'start_verse': start,
        'end_verse': end,
        'proposed_date': proposedDate,
        'completed': 0,
        'completed_date': null,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Marque un bloc comme complété.
  Future<void> markCompleted(int blockId, String completedDate) async {
    final db = await _db.database;
    await db.update(
      'challenge_blocks',
      {'completed': 1, 'completed_date': completedDate},
      where: 'id = ?',
      whereArgs: [blockId],
    );
  }

  /// Met à jour la date de proposition d'un bloc.
  Future<void> updateProposedDate(int blockId, String newDate) async {
    final db = await _db.database;
    await db.update(
      'challenge_blocks',
      {'proposed_date': newDate},
      where: 'id = ?',
      whereArgs: [blockId],
    );
  }

  /// Vérifie si tous les versets du bloc sont lus dans le challenge.
  /// On compare le nombre de versets attendus (end - start + 1) avec
  /// le nombre de lignes dans challenge_verse_reads pour ce bloc.
  Future<bool> isBlockCompleted(int blockId, {required int start, required int end}) async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM challenge_verse_reads WHERE block_id = ?',
      [blockId],
    );
    final count = (result.first['cnt'] as int?) ?? 0;
    final expected = end - start + 1;
    return count >= expected;
  }

  /// Set des blocs déjà proposés (clé "surah_start_end").
  Future<Set<String>> getProposedBlocksSet() async {
    final db = await _db.database;
    final rows = await db.query(
      'challenge_blocks',
      columns: ['surah', 'start_verse', 'end_verse'],
      where: 'proposed_date IS NOT NULL',
    );
    return rows
        .map((r) => '${r['surah']}_${r['start_verse']}_${r['end_verse']}')
        .toSet();
  }

  /// Set des blocs complétés (clé "surah_start_end").
  Future<Set<String>> getCompletedBlocksSet() async {
    final db = await _db.database;
    final rows = await db.query(
      'challenge_blocks',
      columns: ['surah', 'start_verse', 'end_verse'],
      where: 'completed = 1',
    );
    return rows
        .map((r) => '${r['surah']}_${r['start_verse']}_${r['end_verse']}')
        .toSet();
  }

  /// Récupère un bloc par son id.
  Future<ChallengeBlock?> getById(int blockId) async {
    final db = await _db.database;
    final rows = await db.query(
      'challenge_blocks',
      where: 'id = ?',
      whereArgs: [blockId],
    );
    if (rows.isEmpty) return null;
    return ChallengeBlock.fromMap(rows.first);
  }

  /// Supprime toutes les lignes (reset du cycle).
  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('challenge_blocks');
  }
}