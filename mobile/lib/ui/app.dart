import 'package:material_ui/material_ui.dart';

import '../logic/app_controller.dart';
import 'leaderboard_screen.dart';
import 'race_screen.dart';

class FunoApp extends StatefulWidget {
  const FunoApp({super.key, required this.controller, required this.carViewer});

  final AppController controller;

  /// Se inyecta para poder probar la interfaz sin un WebView real.
  final Widget carViewer;

  @override
  State<FunoApp> createState() => _FunoAppState();
}

class _FunoAppState extends State<FunoApp> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fórmula Uno',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF00707A),
        tertiary: const Color(0xFFF25A38),
        brightness: Brightness.dark,
      ),
    ),
    home: Scaffold(
      appBar: AppBar(title: const Text('Fórmula Uno')),
      // IndexedStack conserva la vuelta en curso al cambiar de pestaña.
      body: IndexedStack(
        index: _tab,
        children: [
          RaceScreen(
            controller: widget.controller,
            carViewer: widget.carViewer,
          ),
          LeaderboardScreen(controller: widget.controller),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.speed), label: 'Pista'),
          NavigationDestination(
            icon: Icon(Icons.leaderboard),
            label: 'Leaderboard',
          ),
        ],
      ),
    ),
  );
}
