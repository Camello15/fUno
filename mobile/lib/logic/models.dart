/// Estado de una vuelta respecto al servidor.
enum SyncStatus { pending, synced, rejected }

class Lap {
  const Lap({
    required this.id,
    required this.driverId,
    required this.trackId,
    required this.lapMs,
    required this.recordedAt,
    this.status = SyncStatus.pending,
    this.rejectReason,
  });

  final String id;
  final String driverId;
  final String trackId;
  final int lapMs;
  final DateTime recordedAt;
  final SyncStatus status;
  final String? rejectReason;
}

/// Fila de la clasificación. [provisional] indica que el tiempo sale de una
/// vuelta de este teléfono que el servidor todavía no ha confirmado.
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.position,
    required this.driverId,
    required this.bestLapMs,
    required this.points,
    this.provisional = false,
  });

  final int position;
  final String driverId;
  final int bestLapMs;
  final int points;
  final bool provisional;
}

/// Respuesta del servidor para una vuelta enviada.
class LapResult {
  const LapResult({required this.id, required this.status, this.reason});

  final String id;
  final String status;
  final String? reason;
}

class LeaderboardUpdate {
  const LeaderboardUpdate({
    required this.changed,
    required this.serverTime,
    required this.entries,
  });

  final bool changed;

  /// Se guarda y se devuelve tal cual: solo el servidor sabe interpretarla.
  final String serverTime;
  final List<LeaderboardEntry> entries;
}
