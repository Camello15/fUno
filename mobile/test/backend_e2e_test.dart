import 'package:flutter_test/flutter_test.dart';
import 'package:funo_mobile/data/api_client.dart';
import 'package:funo_mobile/data/catalog.dart';
import 'package:funo_mobile/logic/app_controller.dart';
import 'package:funo_mobile/logic/sync_service.dart';
import 'package:http/io_client.dart';

import 'helpers.dart';

/// Contra el backend real. Se omite salvo que se indique la URL:
///   flutter test test/backend_e2e_test.dart --dart-define=E2E_API_URL=http://localhost:8080
void main() {
  const url = String.fromEnvironment('E2E_API_URL');

  test('vueltas sin conexión llegan al servidor y a otro teléfono', () async {
    // La base puede tener marcas de ejecuciones anteriores: por eso se compara
    // con «menor o igual» en lugar de exigir el tiempo exacto.
    Future<AppController> phone(String baseUrl) async {
      final database = await openTestDatabase();
      addTearDown(database.close);
      return AppController(
        database: database,
        syncService: SyncService(
          database: database,
          api: ApiClient(baseUrl: baseUrl, client: IOClient()),
          trackIds: [for (final track in tracks) track.id],
        ),
      );
    }

    final first = await phone(url);
    for (final driver in ['drv-04', 'drv-05', 'drv-06']) {
      await first.registerLap(
        driverId: driver,
        trackId: 'trk-costa',
        lapMs: 65000,
      );
    }
    expect(first.pendingCount, 3);

    expect(await first.sync(), contains('Vueltas enviadas: 3'));
    expect(first.pendingCount, 0);

    final second = await phone(url);
    await second.sync();
    for (final driver in ['drv-04', 'drv-05', 'drv-06']) {
      final entry = second.leaderboard.singleWhere((e) => e.driverId == driver);
      expect(entry.bestLapMs, lessThanOrEqualTo(65000));
      expect(entry.provisional, isFalse);
    }
  }, skip: url.isEmpty ? 'define E2E_API_URL para ejecutarla' : false);
}
