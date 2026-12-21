import 'package:material_ui/material_ui.dart';

import '../data/catalog.dart';
import '../logic/app_controller.dart';
import 'format.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key, required this.controller});

  final AppController controller;

  Future<void> _sync(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await controller.sync();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final lastSync = controller.lastSync;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              for (final track in tracks)
                ButtonSegment(
                  value: track.id,
                  label: Text(track.name.split(' ').last),
                ),
            ],
            selected: {controller.trackId},
            onSelectionChanged: (ids) => controller.selectTrack(ids.first),
          ),
          const SizedBox(height: 16),
          Text(
            lastSync == null
                ? 'Aún no se ha sincronizado'
                : 'Última sincronización: ${formatDate(lastSync)}',
          ),
          Text('Vueltas pendientes: ${controller.pendingCount}'),
          if (controller.rejectedCount > 0)
            Text('Vueltas rechazadas: ${controller.rejectedCount}'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: controller.syncing ? null : () => _sync(context),
            icon: const Icon(Icons.sync),
            label: Text(controller.syncing ? 'Sincronizando…' : 'Sincronizar'),
          ),
          const SizedBox(height: 12),
          if (controller.leaderboard.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Todavía no hay tiempos en este circuito.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final entry in controller.leaderboard)
            ListTile(
              leading: CircleAvatar(child: Text('${entry.position}')),
              title: Text(driverName(entry.driverId)),
              subtitle: Text(
                entry.provisional
                    ? '${formatLap(entry.bestLapMs)} · provisional'
                    : formatLap(entry.bestLapMs),
              ),
              trailing: Text('${entry.points} pts'),
            ),
        ],
      );
    },
  );
}
