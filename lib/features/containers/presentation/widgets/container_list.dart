import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import '../providers/containers_provider.dart';
import '../../domain/models/container_model.dart';
import '../../../camera/presentation/widgets/barcode_scanner_view.dart';

class ContainerList extends ConsumerWidget {
  const ContainerList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final containersAsync = ref.watch(containersProvider);
    final selectedContainer = ref.watch(selectedContainerProvider);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Contenedores',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: () {
                  _showAddContainerDialog(context, ref);
                },
                child: const Icon(LucideIcons.plus, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),

          
          // Search Bar (Shadcn)
          const ShadInput(
            placeholder: Text('Buscar contenedor...'),
            leading: Padding(
              padding: EdgeInsets.all(8.0),
              child: Icon(LucideIcons.search, size: 16),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Filter Chips (Example)
          Row(
            children: [
              ShadButton.outline(
                size: ShadButtonSize.sm,
                onPressed: () {},
                child: const Text('Todos'),
              ),
              const SizedBox(width: 8),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: () {},
                child: const Text('Pendientes'),
              ),
            ],
          ),
          
          const SizedBox(height: 16),
          
          // List of Containers
          Expanded(
            child: containersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('Error: $err')),
              data: (containers) {
                if (containers.isEmpty) {
                  return Center(
                    child: Text(
                      'No hay contenedores registrados',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                    ),
                  );
                }
                
                return ListView.separated(
                  itemCount: containers.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final container = containers[index];
                    final isSelected = selectedContainer?.id == container.id;
                    
                    return GestureDetector(
                      onTap: () => ref.read(selectedContainerProvider.notifier).set(container),
                      child: Container(
                        decoration: AppTheme.glassDecoration(
                          opacity: isSelected ? 0.2 : 0.05,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          title: Text(
                            container.containerId,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                          subtitle: Text(
                            'Estado: ${container.status.displayName}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 12,
                            ),
                          ),
                          trailing: Icon(
                            isSelected ? LucideIcons.chevronRight : LucideIcons.ellipsisVertical,
                            size: 18,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showAddContainerDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Nuevo Contenedor'),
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
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShadInput(
                  controller: controller,
                  placeholder: const Text('Ej: CONT-123456'),
                  leading: const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Icon(LucideIcons.package, size: 16),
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
                      Text('Escanear Código'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
