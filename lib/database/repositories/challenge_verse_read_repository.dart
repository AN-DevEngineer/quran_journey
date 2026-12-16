import 'package:quran_journey/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class ChallengeVerseReadRepository {
  final _db = DatabaseHelper.instance;

  /// Insère une ligne indiquant que ce verset a été coché dans ce bloc.
  /// Utilise INSERT OR IGNORE pour éviter les doublons (contrainte UNIQUE).
  Future<void> insertRead(int blockId, int surah, int verse) async {
    final db = await _db.database;
    await db.insert(
      'challenge_verse_reads',
      {
        'block_id': blockId,
        'surah': surah,
        'verse': verse,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Supprime la ligne correspondant à ce verset dans ce bloc (décoche).
  Future<void> deleteRead(int blockId, int surah, int verse) async {
    final db = await _db.database;
    await db.delete(
      'challenge_verse_reads',
      where: 'block_id = ? AND surah = ? AND verse = ?',
      whereArgs: [blockId, surah, verse],
    );
  }

  /// Récupère l'ensemble des versets cochés pour un bloc donné.
  /// Retourne un Set de clés "surah_verse".
  Future<Set<String>> getReadVersesForBlock(int blockId) async {
    final db = await _db.database;
    final rows = await db.query(
      'challenge_verse_reads',
      columns: ['surah', 'verse'],
      where: 'block_id = ?',
      whereArgs: [blockId],
    );
    return rows.map((r) => '${r['surah']}_${r['verse']}').toSet();
  }

  /// Vérifie si un verset spécifique est coché dans un bloc donné.
  Future<bool> isVerseRead(int blockId, int surah, int verse) async {
    final db = await _db.database;
    final rows = await db.query(
      'challenge_verse_reads',
      columns: ['id'],
      where: 'block_id = ? AND surah = ? AND verse = ?',
      whereArgs: [blockId, surah, verse],
    );
    return rows.isNotEmpty;
  }

  /// Nombre de versets cochés dans un bloc.
  Future<int> countReadForBlock(int blockId) async {
    final db = await _db.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as cnt FROM challenge_verse_reads WHERE block_id = ?',
      [blockId],
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  /// Supprime toutes les lignes pour un bloc (utile si on annule un challenge).
  Future<void> deleteByBlock(int blockId) async {
    final db = await _db.database;
    await db.delete(
      'challenge_verse_reads',
      where: 'block_id = ?',
      whereArgs: [blockId],
    );
  }

  /// Supprime toutes les lignes (reset du cycle).
  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('challenge_verse_reads');
  }
}