import 'package:material_ui/material_ui.dart';

import '../data/catalog.dart';
import '../logic/app_controller.dart';
import '../logic/models.dart';
import 'format.dart';

class RaceScreen extends StatefulWidget {
  const RaceScreen({
    super.key,
    required this.controller,
    required this.carViewer,
  });

  final AppController controller;
  final Widget carViewer;

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen>
    with SingleTickerProviderStateMixin {
  late final _lap = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  );
  int _lapMs = 0;

  AppController get controller => widget.controller;

  @override
  void dispose() {
    _lap.dispose();
    super.dispose();
  }

  Future<void> _runLap() async {
    // Se fijan al salir: la vuelta pertenece a quien la empezó.
    final driverId = controller.driverId;
    final trackId = controller.trackId;
    setState(() => _lapMs = controller.simulateLapMs());
    try {
      await _lap.forward(from: 0).orCancel;
    } on TickerCanceled {
      return;
    }
    await controller.registerLap(
      driverId: driverId,
      trackId: trackId,
      lapMs: _lapMs,
    );
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Vuelta guardada: ${formatLap(_lapMs)}')),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, _lap]),
    builder: (context, _) {
      final running = _lap.isAnimating;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(aspectRatio: 16 / 9, child: widget.carViewer),
          ),
          const SizedBox(height: 16),
          _Selector(
            label: 'Piloto',
            value: controller.driverId,
            items: {for (final d in drivers) d.id: '${d.name} · ${d.team}'},
            onChanged: running ? null : controller.selectDriver,
          ),
          const SizedBox(height: 12),
          _Selector(
            label: 'Circuito',
            value: controller.trackId,
            items: {for (final t in tracks) t.id: t.name},
            onChanged: running ? null : controller.selectTrack,
          ),
          const SizedBox(height: 20),
          Text(
            formatLap((_lapMs * _lap.value).round()),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.displayMedium
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _lap.value),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: running ? null : _runLap,
            icon: const Icon(Icons.flag),
            label: Text(running ? 'En pista…' : 'Iniciar / Registrar vuelta'),
          ),
          const SizedBox(height: 20),
          for (final lap in controller.laps.take(5)) _LapTile(lap),
        ],
      );
    },
  );
}

class _Selector extends StatelessWidget {
  const _Selector({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final Map<String, String> items;
  final void Function(String)? onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        isDense: true,
        items: [
          for (final item in items.entries)
            DropdownMenuItem(
              value: item.key,
              child: Text(item.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onChanged == null ? null : (id) => onChanged!(id!),
      ),
    ),
  );
}

class _LapTile extends StatelessWidget {
  const _LapTile(this.lap);

  final Lap lap;

  @override
  Widget build(BuildContext context) {
    final (icon, text) = switch (lap.status) {
      SyncStatus.pending => (Icons.schedule, 'Pendiente'),
      SyncStatus.synced => (Icons.cloud_done, 'Sincronizada'),
      SyncStatus.rejected => (
        Icons.error_outline,
        'Rechazada: ${lap.rejectReason ?? 'sin motivo'}',
      ),
    };
    return ListTile(
      dense: true,
      leading: Icon(icon),
      title: Text('${formatLap(lap.lapMs)} · ${driverName(lap.driverId)}'),
      subtitle: Text(text),
    );
  }
}
