import 'package:sqflite/sqflite.dart';

import '../../models/moment.dart';
import '../app_database.dart';

class MomentRepository {
  MomentRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<List<Moment>> getAllActive() async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      where: 'is_deleted = 0',
      orderBy: 'created_at DESC, local_id DESC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  Future<Moment?> getByLocalId(int localId) async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Moment.fromMap(rows.first);
  }

  Future<Moment?> getByServerId(int serverId) async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Moment.fromMap(rows.first);
  }

  Future<List<Moment>> getPendingUploads() async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      where: 'is_synced = 0 AND is_deleted = 0',
      orderBy: 'updated_at ASC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  Future<List<Moment>> getPendingDeletes() async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      where: 'is_deleted = 1',
      orderBy: 'updated_at ASC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  Future<Moment> insert(Moment moment) async {
    final db = await _database.database;
    final id = await db.insert(
      AppDatabase.momentsTable,
      moment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return moment.copyWith(localId: id);
  }

  Future<void> update(Moment moment) async {
    if (moment.localId == null) return;
    final db = await _database.database;
    await db.update(
      AppDatabase.momentsTable,
      moment.toMap(),
      where: 'local_id = ?',
      whereArgs: [moment.localId],
    );
  }

  Future<void> markForDelete(int localId) async {
    final db = await _database.database;
    await db.update(
      AppDatabase.momentsTable,
      {
        'is_deleted': 1,
        'is_synced': 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<void> hardDelete(int localId) async {
    final db = await _database.database;
    await db.delete(
      AppDatabase.momentsTable,
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  /// Merges a server moment into SQLite. Server wins for caption, mood, isPublic.
  Future<void> upsertFromServer(Moment remote) async {
    if (remote.serverId == null) return;
    final existing = await getByServerId(remote.serverId!);
    if (existing == null) {
      await insert(remote.copyWith(isSynced: true, isDeleted: false));
      return;
    }
    if (existing.isDeleted) return;

    final merged = existing.copyWith(
      caption: remote.caption,
      mood: remote.mood,
      color: remote.color ?? existing.color,
      photoUrl: remote.photoUrl ?? existing.photoUrl,
      latitude: remote.latitude ?? existing.latitude,
      longitude: remote.longitude ?? existing.longitude,
      address: remote.address ?? existing.address,
      deviceInfo: remote.deviceInfo ?? existing.deviceInfo,
      isPublic: remote.isPublic,
      isSynced: true,
      createdAt: remote.createdAt,
      updatedAt: remote.updatedAt,
    );
    await update(merged);
  }

  Future<void> removeSyncedNotIn(Set<int> serverIds) async {
    final db = await _database.database;
    final rows = await db.query(
      AppDatabase.momentsTable,
      columns: ['local_id', 'server_id'],
      where: 'is_synced = 1 AND is_deleted = 0 AND server_id IS NOT NULL',
    );
    for (final row in rows) {
      final sid = row['server_id'] as int?;
      final lid = row['local_id'] as int?;
      if (sid != null && lid != null && !serverIds.contains(sid)) {
        await hardDelete(lid);
      }
    }
  }

  Future<void> clearAll() async {
    final db = await _database.database;
    await db.delete(AppDatabase.momentsTable);
  }
}
