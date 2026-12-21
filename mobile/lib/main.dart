import 'package:material_ui/material_ui.dart';

import 'data/api_client.dart';
import 'data/catalog.dart';
import 'data/local_database.dart';
import 'logic/app_controller.dart';
import 'logic/sync_service.dart';
import 'ui/app.dart';
import 'ui/car_viewer.dart';

/// 10.0.2.2 es el equipo anfitrión visto desde el emulador de Android.
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8080',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = await LocalDatabase.open('funo.db');
  final controller = AppController(
    database: database,
    syncService: SyncService(
      database: database,
      api: ApiClient(baseUrl: apiUrl),
      trackIds: [for (final track in tracks) track.id],
    ),
  );
  await controller.refresh();
  runApp(FunoApp(controller: controller, carViewer: const CarViewer()));
}
