import 'package:funo_mobile/data/local_database.dart';
import 'package:funo_mobile/logic/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// SQLite real, en el equipo de desarrollo en lugar de en el teléfono.
Future<LocalDatabase> openTestDatabase([String path = inMemoryDatabasePath]) {
  sqfliteFfiInit();
  return LocalDatabase.open(path, factory: databaseFactoryFfiNoIsolate);
}

Lap testLap(
  String id, {
  String driverId = 'drv-01',
  String trackId = 'trk-costa',
  int lapMs = 70000,
  SyncStatus status = SyncStatus.pending,
}) => Lap(
  id: id,
  driverId: driverId,
  trackId: trackId,
  lapMs: lapMs,
  recordedAt: DateTime.utc(2026),
  status: status,
);
