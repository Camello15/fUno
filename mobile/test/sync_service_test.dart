import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funo_mobile/data/api_client.dart';
import 'package:funo_mobile/data/local_database.dart';
import 'package:funo_mobile/logic/models.dart';
import 'package:funo_mobile/logic/sync_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

void main() {
  late LocalDatabase database;
  setUp(() async => database = await openTestDatabase());
  tearDown(() => database.close());

  SyncService service(MockClientHandler handler) => SyncService(
    database: database,
    api: ApiClient(baseUrl: 'http://test', client: MockClient(handler)),
    trackIds: const ['trk-costa'],
  );

  http.Response json(Object body) => http.Response(jsonEncode(body), 200);

  List<dynamic> lapsIn(http.Request request) =>
      jsonDecode(request.body)['laps'] as List;

  http.Response board({bool changed = true}) => json({
    'track_id': 'trk-costa',
    'changed': changed,
    'server_time': '2026-01-01T12:00:00.123456789Z',
    'entries': [
      if (changed)
        {
          'position': 1,
          'driver_id': 'drv-01',
          'best_lap_ms': 70000,
          'points': 25,
        },
    ],
  });

  http.Response accept(http.Request request) => json({
    'results': [
      for (final lap in lapsIn(request))
        {'id': lap['id'], 'status': 'accepted'},
    ],
  });

  test('éxito: marca, descarga y reutiliza server_time', () async {
    await database.insertLap(testLap('1'));
    final cursors = <String?>[];
    final sync = service((request) async {
      if (request.method == 'POST') return accept(request);
      final cursor = request.url.queryParameters['updated_after'];
      cursors.add(cursor);
      return board(changed: cursor == null);
    });

    expect((await sync.sync()).synced, 1);
    await sync.sync();

    expect(await database.countByStatus(SyncStatus.pending), 0);
    expect(cursors, [null, '2026-01-01T12:00:00.123456789Z']);
    // changed: false no debe borrar lo ya descargado.
    expect(await database.serverLeaderboard('trk-costa'), hasLength(1));
  });

  test('rechazo parcial: conserva el motivo y no se reenvía', () async {
    for (final id in ['1', '2', '3']) {
      await database.insertLap(testLap(id));
    }
    var posts = 0;
    final sync = service((request) async {
      if (request.method == 'GET') return board();
      posts++;
      return json({
        'results': [
          {'id': '1', 'status': 'accepted'},
          {'id': '2', 'status': 'duplicate'},
          {'id': '3', 'status': 'rejected', 'reason': 'lap_too_fast'},
        ],
      });
    });

    final report = await sync.sync();
    await sync.sync();

    expect((report.synced, report.rejected), (2, 1));
    expect(posts, 1);
    final rejected = (await database.lapsForTrack('trk-costa'))
        .singleWhere((lap) => lap.status == SyncStatus.rejected);
    expect((rejected.id, rejected.rejectReason), ('3', 'lap_too_fast'));
  });

  test(
    'fallo de red: siguen pendientes y el reintento usa el mismo id',
    () async {
      await database.insertLap(testLap('1'));
      var offline = true;
      final sent = <String>[];
      final sync = service((request) async {
        if (request.method == 'GET') return board();
        sent.add(lapsIn(request).single['id'] as String);
        if (offline) throw http.ClientException('sin red');
        return accept(request);
      });

      await expectLater(sync.sync(), throwsA(isA<ApiException>()));
      expect(await database.countByStatus(SyncStatus.pending), 1);

      offline = false;
      await sync.sync();
      expect(await database.countByStatus(SyncStatus.pending), 0);
      expect(sent, ['1', '1']);
    },
  );

  test('más de 500 vueltas se envían en varios lotes', () async {
    for (var i = 0; i < 501; i++) {
      await database.insertLap(testLap('$i'));
    }
    final sizes = <int>[];
    final sync = service((request) async {
      if (request.method == 'GET') return board();
      sizes.add(lapsIn(request).length);
      return accept(request);
    });
    await sync.sync();
    expect(sizes, [500, 1]);
  });

  test(
    'si el servidor omite una vuelta, falla en vez de repetir sin fin',
    () async {
      await database.insertLap(testLap('1'));
      final sync = service((request) async => json({'results': []}));
      await expectLater(sync.sync(), throwsA(isA<ApiException>()));
      expect(await database.countByStatus(SyncStatus.pending), 1);
    },
  );
}
