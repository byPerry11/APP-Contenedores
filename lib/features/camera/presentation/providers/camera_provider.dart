import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final cameraProvider = AsyncNotifierProvider<CameraNotifier, CameraController?>(() {
  return CameraNotifier();
});

final flashModeProvider = NotifierProvider<FlashModeNotifier, FlashMode>(() {
  return FlashModeNotifier();
});

class FlashModeNotifier extends Notifier<FlashMode> {
  @override
  FlashMode build() => FlashMode.off;
  
  void set(FlashMode mode) => state = mode;
}

final zoomLevelProvider = NotifierProvider<ZoomLevelNotifier, double>(() {
  return ZoomLevelNotifier();
});

class ZoomLevelNotifier extends Notifier<double> {
  @override
  double build() => 1.0;
  
  void set(double value) => state = value;
}

class CameraNotifier extends AsyncNotifier<CameraController?> {
  @override
  Future<CameraController?> build() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        return null;
      }

      // Usar la cámara trasera por defecto
      final backCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        backCamera,
        ResolutionPreset.ultraHigh, // Alta resolución para evidencia
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      
      // Asegurar que la cámara se limpie correctamente
      ref.onDispose(() {
        controller.dispose();
      });

      return controller;
    } catch (e) {
      // En caso de error, devolvemos null y dejamos que la UI maneje el estado de error
      return null;
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }

  Future<void> toggleFlash() async {
    final controller = state.value;
    if (controller == null) return;

    final currentFlash = ref.read(flashModeProvider);
    FlashMode nextFlash;

    switch (currentFlash) {
      case FlashMode.off:
        nextFlash = FlashMode.always;
        break;
      case FlashMode.always:
        nextFlash = FlashMode.auto;
        break;
      case FlashMode.auto:
      default:
        nextFlash = FlashMode.off;
        break;
    }

    await controller.setFlashMode(nextFlash);
    ref.read(flashModeProvider.notifier).set(nextFlash);
  }

  Future<void> setZoomLevel(double zoom) async {
    final controller = state.value;
    if (controller == null) return;
    
    // El plugin maneja los límites, pero podemos ser preventivos
    final maxZoom = await controller.getMaxZoomLevel();
    final minZoom = await controller.getMinZoomLevel();
    
    final clampedZoom = zoom.clamp(minZoom, maxZoom);
    await controller.setZoomLevel(clampedZoom);
    ref.read(zoomLevelProvider.notifier).set(clampedZoom);
  }
}
