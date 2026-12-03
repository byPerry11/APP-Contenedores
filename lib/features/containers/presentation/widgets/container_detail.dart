import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app_contenedores/features/containers/presentation/providers/containers_provider.dart';
import 'package:app_contenedores/features/containers/presentation/providers/evidence_provider.dart';
import 'package:app_contenedores/features/sync/presentation/providers/sync_provider.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:app_contenedores/features/camera/presentation/widgets/camera_view.dart';
// Imports limpiados
import 'package:app_contenedores/core/theme/app_theme.dart';
import 'package:app_contenedores/features/camera/presentation/providers/camera_provider.dart';
import 'package:app_contenedores/features/containers/presentation/providers/invoices_provider.dart';

class ContainerDetail extends ConsumerWidget {
  const ContainerDetail({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedContainer = ref.watch(selectedContainerProvider);
    final selectedInvoice = ref.watch(selectedInvoiceProvider);
    final syncState = ref.watch(syncProvider);
    final settings = ref.watch(settingsProvider);

    if (selectedContainer == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(LucideIcons.package, size: 64, color: Colors.white.withValues(alpha: 0.2)),
            const SizedBox(height: 16),
            Text(
              'Selecciona un contenedor para comenzar',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.4), fontSize: 18),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with actions
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        selectedContainer.containerId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Indicador de modo
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: settings.isNetworkEnabled
                            ? Colors.blueAccent.withValues(alpha: 0.15)
                            : Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: settings.isNetworkEnabled
                              ? Colors.blueAccent.withValues(alpha: 0.3)
                              : Colors.amber.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              settings.isNetworkEnabled ? LucideIcons.wifi : LucideIcons.hardDrive,
                              size: 10,
                              color: settings.isNetworkEnabled ? Colors.blueAccent : Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              settings.isNetworkEnabled ? 'RED' : 'LOCAL',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: settings.isNetworkEnabled ? Colors.blueAccent : Colors.amber,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'SESIÓN: ${selectedContainer.id.substring(0, 8).toUpperCase()}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 14,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              const Spacer(),

              const SizedBox(width: 12),
              // Botón contextual: Sync SMB o Cerrar Local
              ShadButton(
                onPressed: syncState.status == SyncStatus.syncing 
                  ? null 
                  : () async {
                    if (settings.isNetworkEnabled) {
                      // MODO RED: sincronizar y cerrar
                      final proceed = await showShadDialog<bool>(
                        context: context,
                        builder: (context) => ShadDialog(
                          title: const Text('Cerrar Sesión'),
                          description: const Text('Se guardarán los cambios y se sincronizarán las fotos al servidor.'),
                          actions: [
                            ShadButton.ghost(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancelar'),
                            ),
                            ShadButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Sincronizar y Cerrar'),
                            ),
                          ],
                        ),
                      );

                      if (proceed == true) {
                        await ref.read(syncProvider.notifier).performSync();
                        final finalSyncState = ref.read(syncProvider);
                        
                        if (finalSyncState.status == SyncStatus.success) {
                          ref.read(selectedContainerProvider.notifier).set(null);
                          if (context.mounted) {
                            ShadToaster.of(context).show(
                              const ShadToast(
                                title: Text('Sincronización Exitosa'),
                                description: Text('Los archivos se han subido y borrado localmente.'),
                              ),
                            );
                          }
                        } else if (finalSyncState.status == SyncStatus.error) {
                           if (context.mounted) {
                            ShadToaster.of(context).show(
                              ShadToast.destructive(
                                title: const Text('Error de Sincronización'),
                                description: Text(finalSyncState.lastError ?? 'Ocurrió un problema de red.'),
                              ),
                            );
                          }
                        }
                      }
                    } else {
                      // MODO LOCAL: solo cerrar sesión
                      final proceed = await showShadDialog<bool>(
                        context: context,
                        builder: (context) => ShadDialog(
                          title: const Text('Cerrar Sesión'),
                          description: const Text('Las fotos permanecerán en el dispositivo. Usa "Enviar a Externo" en Ajustes para transferirlas.'),
                          actions: [
                            ShadButton.ghost(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancelar'),
                            ),
                            ShadButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Cerrar'),
                            ),
                          ],
                        ),
                      );

                      if (proceed == true) {
                        ref.read(selectedContainerProvider.notifier).set(null);
                        if (context.mounted) Navigator.pop(context);
                      }
                    }
                  },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    syncState.status == SyncStatus.syncing 
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Icon(settings.isNetworkEnabled ? LucideIcons.circleCheck : LucideIcons.logOut, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      syncState.status == SyncStatus.syncing 
                        ? 'Sincronizando...' 
                        : settings.isNetworkEnabled 
                          ? 'Cerrar Sesión'
                          : 'Cerrar',
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          if (selectedInvoice == null)
            Expanded(
              child: SingleChildScrollView(
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(height: 20),
                      Icon(LucideIcons.fileSearch, size: 64, color: Colors.white.withValues(alpha: 0.1)),
                      const SizedBox(height: 16),
                      Text(
                        'Seleccione o cree un Invoice en el panel lateral\npara habilitar la cámara',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- CAMERA VIEW (MODO VERTICAL) ---
                    Expanded(
                      flex: 4,
                      child: Stack(
                        children: [
                          const CameraView(),
                          
                          // Control de Fila (Top Right de la cámara)
                          Positioned(
                            top: 12,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (ref.watch(currentRowProvider) >= 2) ...[
                                    GestureDetector(
                                      onTap: () {
                                        final current = ref.read(currentRowProvider);
                                        if (current > 1) {
                                          ref.read(currentRowProvider.notifier).set(current - 1);
                                        }
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Colors.white10,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white24),
                                        ),
                                        child: const Icon(LucideIcons.minus, size: 16, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Text(
                                    'FILA ${ref.watch(currentRowProvider)}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: () {
                                      final current = ref.read(currentRowProvider);
                                      ref.read(currentRowProvider.notifier).set(current + 1);
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(LucideIcons.plus, size: 16, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // La galería de evidencias ha sido movida al UnifiedNavigationPanel
                  ],
                ),

                // --- BOTÓN DE CAPTURA LATERAL ---
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0, // Ocupa toda la altura disponible
                  child: Center(
                    child: _SideCaptureButton(
                      onPressed: () {
                        final controller = ref.read(cameraProvider).value;
                        if (controller != null && !ref.read(capturingProvider)) {
                          ref.read(evidenceProvider.notifier).captureEvidence(controller);
                        }
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SideCaptureButton extends ConsumerWidget {
  final VoidCallback onPressed;
  const _SideCaptureButton({required this.onPressed});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isCapturing = ref.watch(capturingProvider);
    
    return GestureDetector(
      onTap: isCapturing ? null : onPressed,
      child: Container(
        width: 72,
        height: 120,
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withValues(alpha: isCapturing ? 0.3 : 0.9),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(36),
            bottomLeft: Radius.circular(36),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
              blurRadius: 20,
              offset: const Offset(-4, 0),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isCapturing ? LucideIcons.refreshCcw : LucideIcons.camera, 
                color: Colors.white, 
                size: 32
              ),
              const SizedBox(height: 8),
              Text(
                isCapturing ? '...' : 'CAP',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
