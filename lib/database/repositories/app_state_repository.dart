import 'package:sqflite/sqflite.dart';
import 'package:quran_journey/database/database_helper.dart';

class AppStateRepository {
  final _db = DatabaseHelper.instance;

  Future<String?> get(String key) async {
    final db = await _db.database;
    final rows = await db.query('app_state', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> set(String key, String value) async {
    final db = await _db.database;
    await db.insert(
      'app_state',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> remove(String key) async {
    final db = await _db.database;
    await db.delete('app_state', where: 'key = ?', whereArgs: [key]);
  }

  Future<int> getInt(String key, {int defaultValue = 0}) async {
    final v = await get(key);
    return v != null ? int.tryParse(v) ?? defaultValue : defaultValue;
  }

  Future<void> setInt(String key, int value) => set(key, value.toString());

  Future<void> resetAll() async {
    final db = await _db.database;
    await db.delete('app_state');
  }
}
