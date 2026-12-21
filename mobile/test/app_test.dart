import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:funo_mobile/data/api_client.dart';
import 'package:funo_mobile/data/local_database.dart';
import 'package:funo_mobile/logic/app_controller.dart';
import 'package:funo_mobile/logic/models.dart';
import 'package:funo_mobile/logic/sync_service.dart';
import 'package:funo_mobile/ui/app.dart';
import 'package:funo_mobile/ui/car_viewer.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

/// Red que siempre falla: equivale al modo avión.
AppController offlineController(LocalDatabase database) => AppController(
  database: database,
  syncService: SyncService(
    database: database,
    api: ApiClient(
      baseUrl: 'http://test',
      client: MockClient((_) async => throw http.ClientException('sin red')),
    ),
    trackIds: const ['trk-costa'],
  ),
);

void main() {
  test('tres vueltas sin conexión sobreviven a cerrar la app', () async {
    final dir = await Directory.systemTemp.createTemp('funo');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/funo.db';

    var database = await openTestDatabase(path);
    var controller = offlineController(database);
    for (final (index, driver) in ['drv-01', 'drv-02', 'drv-03'].indexed) {
      await controller.registerLap(
        driverId: driver,
        trackId: 'trk-costa',
        lapMs: 70000 + index,
      );
    }
    expect(await controller.sync(), contains('siguen guardadas'));
    await database.close();

    database = await openTestDatabase(path);
    controller = offlineController(database);
    await controller.refresh();
    expect(controller.leaderboard, hasLength(3));
    expect(controller.leaderboard.every((e) => e.provisional), isTrue);
    expect(controller.pendingCount, 3);
    await database.close();
  });

  testWidgets('correr una vuelta la guarda aunque se cambie de pestaña', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    // SQLite hace E/S real, y testWidgets usa un reloj simulado.
    final database = (await tester.runAsync(openTestDatabase))!;
    final controller = offlineController(database);
    await tester.pumpWidget(
      FunoApp(controller: controller, carViewer: const CarImage()),
    );

    await tester.tap(find.text('Iniciar / Registrar vuelta'));
    await tester.pump();
    expect(find.text('En pista…'), findsOneWidget);
    await tester.tap(find.text('Leaderboard'));
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 5));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vueltas pendientes: 1'), findsOneWidget);
    expect(find.text('Lía Montalvo'), findsOneWidget);
    expect(find.textContaining('provisional'), findsOneWidget);
    expect(find.text('25 pts'), findsOneWidget);

    final lap = controller.laps.single;
    expect(lap.status, SyncStatus.pending);
    expect(lap.lapMs, inInclusiveRange(60000, 95000));
    await tester.runAsync(database.close);
  });
}
