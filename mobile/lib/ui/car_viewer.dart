import 'package:material_ui/material_ui.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

/// Modelo 3D exportado desde Blender e incluido en la app.
///
/// La imagen fija se muestra hasta que el visor avisa de que cargó. Si el
/// archivo falta o falla, ese aviso no llega y la imagen se queda.
class CarViewer extends StatefulWidget {
  const CarViewer({super.key});

  @override
  State<CarViewer> createState() => _CarViewerState();
}

class _CarViewerState extends State<CarViewer> {
  bool _loaded = false;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ModelViewer(
        src: 'assets/models/car.glb',
        alt: 'Monoplaza fUno',
        autoRotate: true,
        autoRotateDelay: 0,
        disableZoom: true,
        cameraOrbit: '35deg 72deg 75%',
        backgroundColor: const Color(0xFF14191C),
        relatedJs: '''
          const viewer = document.querySelector('model-viewer');
          const ready = () => CarStatus.postMessage('loaded');
          if (viewer.loaded) { ready(); } else { viewer.addEventListener('load', ready); }
        ''',
        javascriptChannels: {
          JavascriptChannel(
            'CarStatus',
            onMessageReceived: (_) {
              if (mounted) setState(() => _loaded = true);
            },
          ),
        },
      ),
      if (!_loaded) const CarImage(),
    ],
  );
}

class CarImage extends StatelessWidget {
  const CarImage({super.key});

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/images/car.png', fit: BoxFit.cover);
}
