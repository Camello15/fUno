import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/api_client.dart';
import '../data/catalog.dart';
import '../data/local_database.dart';
import 'leaderboard_merge.dart';
import 'models.dart';
import 'sync_service.dart';

/// Estado de la app. Las pantallas lo observan y nunca tocan SQL ni HTTP.
class AppController extends ChangeNotifier {
  AppController({required this.database, required this.syncService});

  final LocalDatabase database;
  final SyncService syncService;
  final _random = Random();

  String driverId = drivers.first.id;
  String trackId = tracks.first.id;

  List<LeaderboardEntry> leaderboard = const [];
  List<Lap> laps = const [];
  int pendingCount = 0;
  int rejectedCount = 0;
  DateTime? lastSync;
  bool syncing = false;

  /// Recarga desde SQLite. No depende de la red.
  Future<void> refresh() async {
    final track = trackId;
    final trackLaps = await database.lapsForTrack(track);
    final server = await database.serverLeaderboard(track);
    final sync = await database.lastSync(track);
    final pending = await database.countByStatus(SyncStatus.pending);
    final rejected = await database.countByStatus(SyncStatus.rejected);
    // Si el usuario cambió de circuito mientras se leía, estos datos ya no valen.
    if (track != trackId) return;
    laps = trackLaps;
    leaderboard = mergeLeaderboard(server, trackLaps);
    lastSync = sync;
    pendingCount = pending;
    rejectedCount = rejected;
    notifyListeners();
  }

  void selectDriver(String id) {
    driverId = id;
    notifyListeners();
  }

  Future<void> selectTrack(String id) {
    trackId = id;
    notifyListeners();
    return refresh();
  }

  /// Tiempo simulado entre 60 000 y 95 000 ms, ambos incluidos.
  int simulateLapMs() => 60000 + _random.nextInt(35001);

  /// Se guarda siempre como pendiente, haya o no conexión: así solo existe un
  /// camino de guardado y es el que funciona en modo avión.
  Future<void> registerLap({
    required String driverId,
    required String trackId,
    required int lapMs,
  }) async {
    await database.insertLap(
      Lap(
        id: const Uuid().v4(),
        driverId: driverId,
        trackId: trackId,
        lapMs: lapMs,
        recordedAt: DateTime.now().toUtc(),
      ),
    );
    await refresh();
  }

  /// Devuelve el mensaje que debe ver el usuario.
  Future<String> sync() async {
    if (syncing) return 'Ya se está sincronizando.';
    syncing = true;
    notifyListeners();
    try {
      final report = await syncService.sync();
      final rejected = report.rejected == 0
          ? ''
          : ' Rechazadas: ${report.rejected}.';
      return 'Sincronizado. Vueltas enviadas: ${report.synced}.$rejected';
    } on ApiException catch (error) {
      return '${error.message} Tus vueltas siguen guardadas.';
    } finally {
      syncing = false;
      await refresh();
    }
  }
}
