import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  factory DatabaseHelper() => instance;
  DatabaseHelper._internal();

  /// Version du schéma. 4 = ajout des tables des objectifs.
  static const int schemaVersion = 4;

  static Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'quran_journey.db');
    return openAt(path);
  }

  /// Ouvre la base située à [path] avec la création / migration de l'app.
  /// Utilisé par l'app (via _initDb) et par les tests de migration.
  Future<Database> openAt(String path, {int version = schemaVersion}) {
    return openDatabase(
      path,
      version: version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE verse_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        surah INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        read INTEGER NOT NULL,
        source TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE challenge_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        surah INTEGER NOT NULL,
        part_start INTEGER,
        part_end INTEGER,
        completed INTEGER NOT NULL DEFAULT 0,
        duration_seconds INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE adhkar_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        moment TEXT NOT NULL,
        validated INTEGER NOT NULL DEFAULT 1
      )
    ''');
    await db.execute('''
      CREATE TABLE daily_aggregates (
        date TEXT PRIMARY KEY,
        verses_read INTEGER NOT NULL DEFAULT 0,
        challenges_completed INTEGER NOT NULL DEFAULT 0,
        adhkar_morning INTEGER NOT NULL DEFAULT 0,
        adhkar_evening INTEGER NOT NULL DEFAULT 0,
        adhkar_night INTEGER NOT NULL DEFAULT 0,
        streak INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE verse_progress (
        surah INTEGER NOT NULL,
        verse INTEGER NOT NULL,
        read INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (surah, verse)
      )
    ''');
    await db.execute('''
      CREATE TABLE app_state (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE reading_log (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        date      TEXT NOT NULL,
        surah     INTEGER NOT NULL,
        verse     INTEGER NOT NULL,
        source    TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        UNIQUE(date, surah, verse)
      )
    ''');

    // ── Table des blocs de challenges ────────────────────────────────
    await db.execute('''
      CREATE TABLE challenge_blocks (
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        surah          INTEGER NOT NULL,
        start_verse    INTEGER NOT NULL,
        end_verse      INTEGER NOT NULL,
        proposed_date  TEXT,
        completed      INTEGER NOT NULL DEFAULT 0,
        completed_date TEXT,
        UNIQUE(surah, start_verse, end_verse)
      )
    ''');

    // ── Table des versets cochés dans le cadre d'un challenge ────────
    await db.execute('''
      CREATE TABLE challenge_verse_reads (
        id       INTEGER PRIMARY KEY AUTOINCREMENT,
        block_id INTEGER NOT NULL,
        surah    INTEGER NOT NULL,
        verse    INTEGER NOT NULL,
        UNIQUE(block_id, surah, verse)
      )
    ''');

    await createGoalTables(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Migration vers version 2 : ajout de reading_log
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE reading_log (
          id        INTEGER PRIMARY KEY AUTOINCREMENT,
          date      TEXT NOT NULL,
          surah     INTEGER NOT NULL,
          verse     INTEGER NOT NULL,
          source    TEXT NOT NULL,
          timestamp TEXT NOT NULL,
          UNIQUE(date, surah, verse)
        )
      ''');
    }
    // Migration vers version 3 : ajout des tables de challenges
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE challenge_blocks (
          id             INTEGER PRIMARY KEY AUTOINCREMENT,
          surah          INTEGER NOT NULL,
          start_verse    INTEGER NOT NULL,
          end_verse      INTEGER NOT NULL,
          proposed_date  TEXT,
          completed      INTEGER NOT NULL DEFAULT 0,
          completed_date TEXT,
          UNIQUE(surah, start_verse, end_verse)
        )
      ''');
      await db.execute('''
        CREATE TABLE challenge_verse_reads (
          id       INTEGER PRIMARY KEY AUTOINCREMENT,
          block_id INTEGER NOT NULL,
          surah    INTEGER NOT NULL,
          verse    INTEGER NOT NULL,
          UNIQUE(block_id, surah, verse)
        )
      ''');
    }
    // Migration vers version 4 : ajout des tables des objectifs
    // (aucune table existante n'est modifiée ni supprimée).
    if (oldVersion < 4) {
      await createGoalTables(db);
    }
  }

  /// Tables des objectifs. `IF NOT EXISTS` : la création peut être rejouée
  /// sans risque.
  static Future<void> createGoalTables(Database db) async {
    // Les objectifs : liste de juz entre deux dates.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS goals (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        juz         TEXT NOT NULL,
        start_date  TEXT NOT NULL,
        end_date    TEXT NOT NULL,
        status      TEXT NOT NULL DEFAULT 'active',
        closed_date TEXT
      )
    ''');

    // Versets cochés via l'extrait d'un objectif (mémoire propre à l'objectif,
    // comme challenge_verse_reads), avec la date de la coche.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS goal_verse_reads (
        id        INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_id   INTEGER NOT NULL,
        surah     INTEGER NOT NULL,
        verse     INTEGER NOT NULL,
        read_date TEXT NOT NULL,
        UNIQUE(goal_id, surah, verse)
      )
    ''');

    // Extrait du jour : un par objectif et par date, figé pour la journée.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS goal_extracts (
        goal_id     INTEGER NOT NULL,
        date        TEXT NOT NULL,
        start_surah INTEGER NOT NULL,
        start_verse INTEGER NOT NULL,
        end_surah   INTEGER NOT NULL,
        end_verse   INTEGER NOT NULL,
        PRIMARY KEY (goal_id, date)
      )
    ''');
  }
}