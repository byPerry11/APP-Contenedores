import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';

import '../widgets/unified_navigation_panel.dart';
import '../widgets/container_detail.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../providers/invoices_provider.dart';
import '../providers/evidence_provider.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  Future<bool> _confirmExit(BuildContext context, WidgetRef ref) async {
    final pending = ref.read(pendingCountProvider);
    final result = await showShadDialog<bool>(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Evidencias pendientes'),
        description: Text(
          'Hay $pending evidencia${pending == 1 ? '' : 's'} pendiente${pending == 1 ? '' : 's'} de procesar.\n'
          'Si sales ahora, las fotos capturadas se perderán.',
        ),
        actions: [
          ShadButton.ghost(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Esperar'),
          ),
          ShadButton.destructive(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Salir y perder'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedInvoice = ref.watch(selectedInvoiceProvider);
    final isProcessing = ref.watch(processingProvider);

    return PopScope(
      canPop: !isProcessing,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _confirmExit(context, ref);
        if (shouldPop && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: Stack(
          children: [
            // Background accents for glass effect
            Positioned(
              top: -100,
              right: -100,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.primaryColor.withValues(alpha: 0.2),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 100, sigmaY: 100),
                  child: Container(color: Colors.transparent),
                ),
              ),
            ),
            
            SafeArea(
              child: Column(
                children: [
                  // Header Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Row(
                      children: [
                        ShadButton.ghost(
                          onPressed: isProcessing
                              ? () => _confirmExit(context, ref)
                              : () => Navigator.pop(context),
                          child: const Icon(LucideIcons.arrowLeft, size: 24, color: Colors.white),
                        ),
                      const SizedBox(width: 16),
                      Image.asset(
                        'assets/images/logo.png',
                        height: 32,
                        errorBuilder: (ctx, err, stack) => const Icon(LucideIcons.package, color: Colors.white, size: 32),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gestión de Contenedores',
                            style: TextStyle(color: Colors.white38, fontSize: 12),
                          ),
                          Text(
                            selectedInvoice != null 
                              ? 'Invoice: ${selectedInvoice.number}'
                              : 'Seleccione Invoice',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Botón de Sincronizar (Manual trigger)
                      ShadButton.outline(
                        size: ShadButtonSize.sm,
                        onPressed: () {
                          // TODO: Trigger manual sync
                        },
                        child: const Row(
                          children: [
                            Icon(LucideIcons.refreshCw, size: 16),
                            SizedBox(width: 8),
                            Text('Sincronizar'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Content Area
                Expanded(
                  child: OrientationBuilder(
                    builder: (context, orientation) {
                      if (orientation == Orientation.landscape) {
                        // MODO HORIZONTAL: Panel lateral + Cámara (maximizado)
                        return Row(
                          children: [
                            const SizedBox(
                              width: 320,
                              child: UnifiedNavigationPanel(axis: Axis.vertical),
                            ),
                            Container(
                              width: 1,
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                            const Expanded(
                              child: ContainerDetail(),
                            ),
                          ],
                        );
                      } else {
                        // MODO VERTICAL: Cámara arriba + Panel abajo
                        return Column(
                          children: [
                            const Expanded(
                              child: ContainerDetail(),
                            ),
                            Container(
                              height: 1,
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                            const SizedBox(
                              height: 220, // Espacio fijo para el panel inferior
                              child: UnifiedNavigationPanel(axis: Axis.horizontal),
                            ),
                          ],
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

        ],
      ),
    ),
  );
  }
}
