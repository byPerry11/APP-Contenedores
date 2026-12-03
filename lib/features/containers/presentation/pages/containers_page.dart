import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import '../providers/containers_provider.dart';
import '../providers/invoices_provider.dart';
import '../providers/evidence_provider.dart';
import 'home_page.dart';
import '../../../settings/presentation/widgets/settings_dialog.dart';
import '../../domain/models/container_model.dart';
import '../../../camera/presentation/widgets/barcode_scanner_view.dart';

class ContainersPage extends ConsumerWidget {
  const ContainersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final containersAsync = ref.watch(containersProvider);
    final selectedIds = ref.watch(containerSelectionProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Stack(
        children: [
          // Background accents
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primaryColor.withValues(alpha: 0.15),
              ),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 120, sigmaY: 120),
                child: Container(color: Colors.transparent),
              ),
            ),
          ),
          
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(context, ref, selectedIds),
                  const SizedBox(height: 40),
                  Expanded(
                    child: containersAsync.when(
                      data: (containers) => _buildContainerGrid(context, ref, containers),
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (err, _) => Center(child: Text('Error: $err', style: const TextStyle(color: Colors.white70))),
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          // Floating Action Button
          Positioned(
            bottom: 32,
            right: 32,
            child: ShadButton(
              size: ShadButtonSize.lg,
              onPressed: () => _showAddContainerDialog(context, ref),
              child: const Row(
                children: [
                  Icon(LucideIcons.plus, size: 20),
                  SizedBox(width: 8),
                  Text('Nuevo Contenedor'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, Set<String> selectedIds) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Image.asset(
              'assets/images/logo.png',
              height: 48,
              errorBuilder: (ctx, err, stack) => const Icon(LucideIcons.package, color: Colors.white, size: 48),
            ),
            const SizedBox(width: 20),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestión de Contenedores',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -1,
                  ),
                ),
                Text(
                  'Selecciona o escanea un contenedor para ver sus facturas',
                  style: TextStyle(color: Colors.white60, fontSize: 16),
                ),
              ],
            ),
          ],
        ),
        if (selectedIds.isNotEmpty)
          Row(
            children: [
              Text(
                '${selectedIds.length} seleccionados',
                style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 16),
              ShadButton.destructive(
                size: ShadButtonSize.sm,
                onPressed: () => _deleteSelectedContainers(context, ref, selectedIds.toList()),
                child: const Icon(LucideIcons.trash2, size: 20),
              ),
              const SizedBox(width: 8),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: () => ref.read(containerSelectionProvider.notifier).clear(),
                child: const Icon(LucideIcons.x, size: 20),
              ),
            ],
          )
        else
          Row(
            children: [
              ShadButton.outline(
                onPressed: () {
                  showShadDialog(
                    context: context,
                    builder: (context) => const SettingsDialog(),
                  );
                },
                child: const Icon(LucideIcons.settings, size: 20),
              ),
              const SizedBox(width: 12),
              ShadButton.outline(
                onPressed: () => _confirmReset(context, ref),
                child: const Icon(LucideIcons.refreshCw, size: 20),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildContainerGrid(BuildContext context, WidgetRef ref, List<ContainerModel> containers) {
    final selectedIds = ref.watch(containerSelectionProvider);

    if (containers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.package, size: 64, color: Colors.white.withValues(alpha: 0.1)),
            const SizedBox(height: 16),
            const Text(
              'No hay contenedores registrados todavía',
              style: TextStyle(color: Colors.white38),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisExtent: 160,
        crossAxisSpacing: 20,
        mainAxisSpacing: 20,
      ),
      itemCount: containers.length,
      itemBuilder: (context, index) {
        final container = containers[index];
        final isSelected = selectedIds.contains(container.id);

        return GestureDetector(
          onLongPress: () {
            ref.read(containerSelectionProvider.notifier).select(container.id);
          },
          onTap: () {
            if (selectedIds.isNotEmpty) {
              ref.read(containerSelectionProvider.notifier).toggle(container.id);
            } else {
              // BUG FIX: Limpiar estados anteriores antes de entrar al nuevo contexto
              ref.read(selectedContainerProvider.notifier).set(container);
              ref.read(selectedInvoiceProvider.notifier).select(null);
              ref.read(currentRowProvider.notifier).set(1);
              
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HomePage()),
              );
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: AppTheme.glassDecoration(
              opacity: isSelected ? 0.15 : 0.05,
              borderRadius: BorderRadius.circular(24),
            ).copyWith(
              border: isSelected 
                ? Border.all(color: AppTheme.primaryColor, width: 2)
                : Border.all(color: Colors.white.withValues(alpha: 0.05), width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(LucideIcons.package, color: AppTheme.primaryColor),
                  ),
                  const Spacer(),
                  Text(
                    container.containerId,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Estado: ${container.status.displayName}',
                    style: const TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showAddContainerDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Nuevo Contenedor'),
        description: const Text('Escanea el ID o ingrésalo manualmente.'),
        actions: [
          ShadButton.ghost(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ShadButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                ref.read(containersProvider.notifier).addContainer(controller.text);
                Navigator.pop(context);
              }
            },
            child: const Text('Crear Contenedor'),
          ),
        ],
        child: Container(
          width: 400,
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShadInput(
                controller: controller,
                placeholder: const Text('CONT-000000'),
                leading: const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Icon(LucideIcons.hash, size: 16),
                ),
              ),
              const SizedBox(height: 16),
              ShadButton.outline(
                width: double.infinity,
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => BarcodeScannerView(
                        onDetect: (code) {
                          controller.text = code;
                        },
                      ),
                    ),
                  );
                },
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(LucideIcons.scanLine, size: 18),
                    SizedBox(width: 8),
                    Text('Escanear Contenedor'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmReset(BuildContext context, WidgetRef ref) {
    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Resetear Aplicación'),
        description: const Text('Esta acción borrará todos los datos locales para comenzar limpio. ¿Estás seguro?'),
        actions: [
          ShadButton.ghost(
            onPressed: () => Navigator.pop(context),
            child: const Text('No, cancelar'),
          ),
          ShadButton.destructive(
            onPressed: () {
              ref.read(invoicesProvider.notifier).resetApp();
              Navigator.pop(context);
            },
            child: const Text('Sí, resetear'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSelectedContainers(BuildContext context, WidgetRef ref, List<String> ids) async {
    final hasUnsynced = await ref.read(containersProvider.notifier).hasUnsyncedEvidence(ids);

    if (!context.mounted) return;

    final confirm = await showShadDialog<bool>(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Eliminar Contenedores'),
        description: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿Estás seguro de que deseas eliminar ${ids.length} contenedores?'),
            if (hasUnsynced) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.triangleAlert, color: Colors.red, size: 20),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        '¡ADVERTENCIA!\nHay evidencias SIN RESPALDAR en estos contenedores. Se perderán permanentemente.',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          ShadButton.ghost(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          ShadButton.destructive(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar Todo'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(containersProvider.notifier).deleteContainers(ids);
      ref.read(containerSelectionProvider.notifier).clear();
    }
  }
}
