import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._({this.dbPathOverride});

  static final AppDatabase instance = AppDatabase._();

  /// Creates an isolated instance for tests (e.g., inMemoryDatabasePath).
  factory AppDatabase.forTesting({required String path}) {
    return AppDatabase._(dbPathOverride: path);
  }

  static const String _dbName = 'capture_your_moment.db';
  static const int _dbVersion = 1;
  static const String momentsTable = 'moments';

  final String? dbPathOverride;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final path = dbPathOverride ?? p.join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (db, version) async {
        await _createSchemaV1(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Schema migration plan:
        // v1 -> v2: add future columns via ALTER TABLE and keep existing moments intact.
        if (oldVersion < 1) {
          await _createSchemaV1(db);
        }
      },
    );
  }

  Future<void> _createSchemaV1(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $momentsTable (
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id INTEGER UNIQUE,
        caption TEXT NOT NULL,
        mood TEXT NOT NULL,
        color TEXT,
        photo_path TEXT,
        photo_url TEXT,
        latitude REAL,
        longitude REAL,
        address TEXT,
        device_info TEXT,
        is_public INTEGER NOT NULL DEFAULT 0,
        is_synced INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_moments_updated_at
      ON $momentsTable (updated_at DESC);
    ''');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }
}
