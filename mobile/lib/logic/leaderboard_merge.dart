import 'models.dart';

const _points = [25, 18, 15, 12, 10, 8, 6, 4, 2, 1];

/// Combina la última clasificación descargada con las vueltas de este teléfono.
///
/// Repite el cálculo de puntos del servidor solo para dar una vista previa sin
/// conexión. El resultado oficial siempre es el del backend y lo reemplaza al
/// sincronizar. Las vueltas `synced` también cuentan: si se enviaron pero falló
/// la descarga posterior, no deben desaparecer de la pantalla.
List<LeaderboardEntry> mergeLeaderboard(
  List<LeaderboardEntry> server,
  List<Lap> localLaps,
) {
  final best = {
    for (final entry in server)
      entry.driverId: (ms: entry.bestLapMs, provisional: false),
  };
  for (final lap in localLaps) {
    if (lap.status == SyncStatus.rejected) continue;
    final current = best[lap.driverId];
    if (current == null || lap.lapMs < current.ms) {
      best[lap.driverId] = (ms: lap.lapMs, provisional: true);
    }
  }

  // En un empate manda el orden del servidor, que sí conoce los desempates.
  final serverPosition = {for (final e in server) e.driverId: e.position};
  int position(String id) => serverPosition[id] ?? server.length + 1;
  final ranked = best.entries.toList()
    ..sort((a, b) {
      final byTime = a.value.ms.compareTo(b.value.ms);
      if (byTime != 0) return byTime;
      final byServer = position(a.key).compareTo(position(b.key));
      return byServer != 0 ? byServer : a.key.compareTo(b.key);
    });

  return [
    for (final (index, item) in ranked.indexed)
      LeaderboardEntry(
        position: index + 1,
        driverId: item.key,
        bestLapMs: item.value.ms,
        points: index < _points.length ? _points[index] : 0,
        provisional: item.value.provisional,
      ),
  ];
}
