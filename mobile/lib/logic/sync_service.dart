import '../data/api_client.dart';
import '../data/local_database.dart';
import 'models.dart';

class SyncReport {
  const SyncReport({required this.synced, required this.rejected});

  final int synced;
  final int rejected;
}

/// Envía lo pendiente y después descarga. En ese orden, la clasificación que
/// baja ya incluye las vueltas recién enviadas.
class SyncService {
  SyncService({
    required this.database,
    required this.api,
    required this.trackIds,
  });

  final LocalDatabase database;
  final ApiClient api;
  final List<String> trackIds;

  /// Máximo que acepta `POST /sync/batch`.
  static const batchSize = 500;

  /// Lanza [ApiException] si falla la red. Lo ya confirmado queda guardado y el
  /// resto sigue `pending`; reintentar es seguro porque el id no cambia.
  Future<SyncReport> sync() async {
    var synced = 0;
    var rejected = 0;

    while (true) {
      final batch = await database.pendingLaps(limit: batchSize);
      if (batch.isEmpty) break;
      final results = {
        for (final result in await api.sendBatch(batch)) result.id: result,
      };
      for (final lap in batch) {
        final result = results[lap.id];
        switch (result?.status) {
          case 'accepted' || 'duplicate':
            await database.markLap(lap.id, SyncStatus.synced);
            synced++;
          case 'rejected':
            await database.markLap(
              lap.id,
              SyncStatus.rejected,
              reason: result!.reason,
            );
            rejected++;
          default:
            // Sin este corte, una vuelta sin respuesta se reenviaría sin fin.
            throw const ApiException(
              'El servidor no confirmó todas las vueltas.',
            );
        }
      }
    }

    for (final trackId in trackIds) {
      final update = await api.leaderboard(
        trackId,
        updatedAfter: await database.serverTime(trackId),
      );
      await database.saveLeaderboard(trackId, update, DateTime.now());
    }
    return SyncReport(synced: synced, rejected: rejected);
  }
}
