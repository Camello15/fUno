import 'package:sqflite/sqflite.dart';

import '../logic/models.dart';

/// Único lugar con SQL. Es la fuente de verdad de la interfaz: la red solo
/// escribe aquí y las pantallas solo leen de aquí.
class LocalDatabase {
  LocalDatabase._(this._db);

  final Database _db;

  /// [factory] permite usar SQLite de escritorio en las pruebas.
  static Future<LocalDatabase> open(
    String path, {
    DatabaseFactory? factory,
  }) async {
    final db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: OpenDatabaseOptions(version: 1, onCreate: _create),
    );
    return LocalDatabase._(db);
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE laps (
        id TEXT PRIMARY KEY,
        driver_id TEXT NOT NULL,
        track_id TEXT NOT NULL,
        lap_ms INTEGER NOT NULL,
        recorded_at TEXT NOT NULL,
        sync_status TEXT NOT NULL,
        reject_reason TEXT
      )''');
    await db.execute('CREATE INDEX laps_status_idx ON laps (sync_status)');
    await db.execute('''
      CREATE TABLE leaderboard (
        track_id TEXT NOT NULL,
        driver_id TEXT NOT NULL,
        position INTEGER NOT NULL,
        best_lap_ms INTEGER NOT NULL,
        points INTEGER NOT NULL,
        PRIMARY KEY (track_id, driver_id)
      )''');
    await db.execute('''
      CREATE TABLE sync_state (
        track_id TEXT PRIMARY KEY,
        server_time TEXT NOT NULL,
        synced_at TEXT NOT NULL
      )''');
  }

  Future<void> insertLap(Lap lap) => _db.insert('laps', {
    'id': lap.id,
    'driver_id': lap.driverId,
    'track_id': lap.trackId,
    'lap_ms': lap.lapMs,
    'recorded_at': lap.recordedAt.toUtc().toIso8601String(),
    'sync_status': lap.status.name,
    'reject_reason': lap.rejectReason,
  });

  Future<List<Lap>> pendingLaps({required int limit}) async {
    final rows = await _db.query(
      'laps',
      where: 'sync_status = ?',
      whereArgs: [SyncStatus.pending.name],
      orderBy: 'recorded_at',
      limit: limit,
    );
    return rows.map(_lapFromRow).toList();
  }

  Future<List<Lap>> lapsForTrack(String trackId) async {
    final rows = await _db.query(
      'laps',
      where: 'track_id = ?',
      whereArgs: [trackId],
      orderBy: 'recorded_at DESC',
    );
    return rows.map(_lapFromRow).toList();
  }

  Future<int> countByStatus(SyncStatus status) async =>
      Sqflite.firstIntValue(
        await _db.rawQuery('SELECT COUNT(*) FROM laps WHERE sync_status = ?', [
          status.name,
        ]),
      ) ??
      0;

  Future<void> markLap(String id, SyncStatus status, {String? reason}) =>
      _db.update(
        'laps',
        {'sync_status': status.name, 'reject_reason': reason},
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<List<LeaderboardEntry>> serverLeaderboard(String trackId) async {
    final rows = await _db.query(
      'leaderboard',
      where: 'track_id = ?',
      whereArgs: [trackId],
      orderBy: 'position',
    );
    return [
      for (final row in rows)
        LeaderboardEntry(
          position: row['position'] as int,
          driverId: row['driver_id'] as String,
          bestLapMs: row['best_lap_ms'] as int,
          points: row['points'] as int,
        ),
    ];
  }

  Future<String?> serverTime(String trackId) async =>
      (await _syncState(trackId))?['server_time'] as String?;

  Future<DateTime?> lastSync(String trackId) async {
    final value = (await _syncState(trackId))?['synced_at'] as String?;
    return value == null ? null : DateTime.parse(value);
  }

  /// La clasificación y su marca van en una transacción: si la app muere en
  /// medio, no puede quedar una marca nueva junto a datos viejos.
  Future<void> saveLeaderboard(
    String trackId,
    LeaderboardUpdate update,
    DateTime syncedAt,
  ) => _db.transaction((txn) async {
    if (update.changed) {
      await txn.delete(
        'leaderboard',
        where: 'track_id = ?',
        whereArgs: [trackId],
      );
      for (final entry in update.entries) {
        await txn.insert('leaderboard', {
          'track_id': trackId,
          'driver_id': entry.driverId,
          'position': entry.position,
          'best_lap_ms': entry.bestLapMs,
          'points': entry.points,
        });
      }
    }
    await txn.insert('sync_state', {
      'track_id': trackId,
      'server_time': update.serverTime,
      'synced_at': syncedAt.toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  });

  Future<void> close() => _db.close();

  Future<Map<String, Object?>?> _syncState(String trackId) async {
    final rows = await _db.query(
      'sync_state',
      where: 'track_id = ?',
      whereArgs: [trackId],
    );
    return rows.isEmpty ? null : rows.first;
  }

  static Lap _lapFromRow(Map<String, Object?> row) => Lap(
    id: row['id'] as String,
    driverId: row['driver_id'] as String,
    trackId: row['track_id'] as String,
    lapMs: row['lap_ms'] as int,
    recordedAt: DateTime.parse(row['recorded_at'] as String),
    status: SyncStatus.values.byName(row['sync_status'] as String),
    rejectReason: row['reject_reason'] as String?,
  );
}
