import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../providers/camera_provider.dart';
import '../../../containers/presentation/providers/evidence_provider.dart';
import '../../../../core/theme/app_theme.dart';

class CameraView extends ConsumerWidget {
  const CameraView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cameraAsync = ref.watch(cameraProvider);

    return Container(
      decoration: AppTheme.glassDecoration(
        opacity: 0.05,
        borderRadius: BorderRadius.circular(24),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: cameraAsync.when(
          data: (controller) {
            if (controller == null || !controller.value.isInitialized) {
              return _buildErrorState(ref, "No se encontró el hardware de la cámara.");
            }

            final isCapturing = ref.watch(capturingProvider);
            final flashMode = ref.watch(flashModeProvider);
            final zoomLevel = ref.watch(zoomLevelProvider);

            double baseZoom = 1.0;

            return Stack(
              fit: StackFit.expand,
              children: [
                // Vista Previa de la Cámara con Gestos de Zoom
                GestureDetector(
                  onScaleStart: (details) {
                    baseZoom = ref.read(zoomLevelProvider);
                  },
                  onScaleUpdate: (details) {
                    final newZoom = baseZoom * details.scale;
                    ref.read(cameraProvider.notifier).setZoomLevel(newZoom);
                  },
                  child: CameraPreview(controller),
                ),

                // Overlay de Guía (Opcional, pero da look premium)
                CustomPaint(painter: _CameraGuidePainter()),

                // Controles Superiores: Flash
                Positioned(
                  top: 20,
                  left: 20,
                  child: GestureDetector(
                    onTap: () => ref.read(cameraProvider.notifier).toggleFlash(),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Icon(
                        flashMode == FlashMode.off 
                          ? LucideIcons.zapOff 
                          : flashMode == FlashMode.always 
                            ? LucideIcons.zap 
                            : LucideIcons.zap,
                        size: 20,
                        color: flashMode == FlashMode.off ? Colors.white54 : Colors.yellowAccent,
                      ),
                    ),
                  ),
                ),
                
                // Control de Zoom: Indicador + Botones
                Positioned(
                  right: 12,
                  top: 80,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Botón Zoom +
                      GestureDetector(
                        onTap: () {
                          ref.read(cameraProvider.notifier).setZoomLevel(zoomLevel + 0.5);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(LucideIcons.plus, size: 18, color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Indicador de nivel de zoom
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          '${zoomLevel.toStringAsFixed(1)}x',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Botón Zoom -
                      GestureDetector(
                        onTap: () {
                          ref.read(cameraProvider.notifier).setZoomLevel(zoomLevel - 0.5);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Icon(LucideIcons.minus, size: 18, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),

                // --- LOADING OVERLAY (NEW) ---
                if (isCapturing)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.4),
                          child: const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(color: AppTheme.primaryColor),
                                SizedBox(height: 16),
                                Text(
                                  "Procesando evidencia...",
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  "Aplicando marca de agua",
                                  style: TextStyle(color: Colors.white60, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                
                // Indicador de Estado (Opcional)
                Positioned(
                  top: 20,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.circle, size: 8, color: Colors.red),
                          SizedBox(width: 8),
                          Text(
                            "LIVE",
                            style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          loading: () => const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppTheme.primaryColor),
                SizedBox(height: 16),
                Text("Inicializando hardware...", style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          error: (err, stack) => _buildErrorState(ref, err.toString()),
        ),
      ),
    );
  }

  Widget _buildErrorState(WidgetRef ref, String error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.cameraOff, size: 48, color: Colors.white24),
          const SizedBox(height: 16),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 24),
          ShadButton.outline(
            onPressed: () => ref.read(cameraProvider.notifier).refresh(),
            child: const Text("Reintentar"),
          ),
        ],
      ),
    );
  }
}

class _CameraGuidePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Dibujar regla de tercios simple
    canvas.drawLine(Offset(size.width / 3, 0), Offset(size.width / 3, size.height), paint);
    canvas.drawLine(Offset(2 * size.width / 3, 0), Offset(2 * size.width / 3, size.height), paint);
    canvas.drawLine(Offset(0, size.height / 3), Offset(size.width, size.height / 3), paint);
    canvas.drawLine(Offset(0, 2 * size.height / 3), Offset(size.width, 2 * size.height / 3), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
