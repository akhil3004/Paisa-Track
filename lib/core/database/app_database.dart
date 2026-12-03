import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'database_migrations.dart';
import 'seed_data.dart';

/// Owns the SQLite connection lifecycle.
///
/// A database factory and/or explicit path can be injected so tests can use
/// `sqflite_common_ffi` or a temporary file without touching app storage.
class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this.databasePath})
    : _factory = factory ?? databaseFactory;

  static const String databaseFileName = 'paisa_track.db';

  final DatabaseFactory _factory;
  final String? databasePath;

  Database? _connection;
  Future<Database>? _opening;
  String? _resolvedPath;

  bool get isOpen => _connection?.isOpen ?? false;

  String? get resolvedPath => _resolvedPath;

  Future<Database> get database {
    final existing = _connection;
    if (existing != null && existing.isOpen) {
      return Future<Database>.value(existing);
    }
    return _opening ??= _open()
        .then((db) {
          _connection = db;
          return db;
        })
        .whenComplete(() {
          _opening = null;
        });
  }

  Future<Database> open() => database;

  Future<Database> _open() async {
    final path =
        databasePath ??
        p.join(await _factory.getDatabasesPath(), databaseFileName);
    _resolvedPath = path;

    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: kDatabaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await createSchemaV1(db);
          await seedApplicationData(db);
        },
        onUpgrade: migrateDatabase,
        onDowngrade: (db, oldVersion, newVersion) async {
          throw StateError(
            'Refusing to downgrade database from v$oldVersion to v$newVersion. '
            'Existing financial records were not modified.',
          );
        },
      ),
    );
  }

  Future<void> close() async {
    final pending = _opening;
    if (pending != null) {
      await pending;
    }
    final db = _connection;
    _connection = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
