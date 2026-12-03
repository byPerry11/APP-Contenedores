import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import '../providers/containers_provider.dart';
import '../providers/invoices_provider.dart';
import '../providers/evidence_provider.dart';
import '../../domain/models/container_model.dart';
import '../../domain/models/invoice_model.dart';
import '../../../camera/presentation/pages/photo_viewer_page.dart';

class UnifiedNavigationPanel extends ConsumerWidget {
  final Axis axis;

  const UnifiedNavigationPanel({super.key, this.axis = Axis.vertical});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedContainer = ref.watch(selectedContainerProvider);
    final selectedInvoice = ref.watch(selectedInvoiceProvider);

    return Container(
      color: AppTheme.backgroundColor,
      child: _buildMainContent(context, ref, selectedContainer, selectedInvoice),
    );
  }

  Widget _buildMainContent(BuildContext context, WidgetRef ref, ContainerModel? container, InvoiceModel? invoice) {
    if (container == null) {
      // En el flujo actual, HomePage siempre se abre con un contenedor.
      // Si por alguna razón es nulo, volvemos al menú principal.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.pop(context);
      });
      return const Center(child: CircularProgressIndicator());
    }
    
    if (invoice == null) {
      return _buildInvoicesList(context, ref, container);
    }

    return _buildEvidenceGallery(context, ref, container, invoice);
  }

  Widget _buildInvoicesList(BuildContext context, WidgetRef ref, ContainerModel container) {
    final invoicesAsync = ref.watch(invoicesProvider);
    final isProcessing = ref.watch(processingProvider);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: isProcessing
                    ? () => _blockBackWhileProcessing(context, ref)
                    : () => Navigator.pop(context),
                child: const Icon(LucideIcons.arrowLeft, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Invoices para:', style: TextStyle(color: Colors.white38, fontSize: 10)),
                    Text(
                      container.containerId,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: () {
                  _showAddInvoiceDialog(context, ref);
                },
                child: const Icon(LucideIcons.plus, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: invoicesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('Error: $err')),
              data: (invoices) {
                if (invoices.isEmpty) {
                  return Center(
                    child: Text(
                      'No hay invoices',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                    ),
                  );
                }

                return ListView.separated(
                  scrollDirection: axis,
                  itemCount: invoices.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12, width: 12),
                  itemBuilder: (context, index) {
                    final invoice = invoices[index];
                    return GestureDetector(
                      onTap: () {
                        ref.read(selectedInvoiceProvider.notifier).select(invoice);
                        ref.read(currentRowProvider.notifier).set(1);
                      },
                      child: Container(
                        width: axis == Axis.horizontal ? 180 : null,
                        decoration: AppTheme.glassDecoration(
                          opacity: 0.05,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          title: Text(
                            invoice.number,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            invoice.status.displayName,
                            style: TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                          trailing: const Icon(LucideIcons.camera, size: 16, color: Colors.white38),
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

  Future<void> _blockBackWhileProcessing(BuildContext context, WidgetRef ref) async {
    final pending = ref.read(pendingCountProvider);
    if (!context.mounted) return;
    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Procesando evidencias'),
        description: Text(
          'Espera a que terminen de procesarse las $pending evidencias pendientes.',
        ),
        actions: [
          ShadButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  Widget _buildEvidenceGallery(BuildContext context, WidgetRef ref, ContainerModel container, InvoiceModel invoice) {
    final evidencesAsync = ref.watch(evidenceProvider);
    final isProcessing = ref.watch(processingProvider);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShadButton.ghost(
                size: ShadButtonSize.sm,
                onPressed: isProcessing
                    ? () => _blockBackWhileProcessing(context, ref)
                    : () => ref.read(selectedInvoiceProvider.notifier).select(null),
                child: const Icon(LucideIcons.arrowLeft, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Evidencias: ${container.containerId}', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                    Text(
                      'Invoice: ${invoice.number}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: evidencesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => Center(child: Text('Error: $err')),
              data: (evidences) {
                if (evidences.isEmpty) {
                  return Center(
                    child: Text(
                      'Sin evidencias aún',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.4)),
                    ),
                  );
                }

                return ListView.separated(
                  scrollDirection: axis,
                  itemCount: evidences.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12, width: 12),
                  itemBuilder: (context, index) {
                    final evidence = evidences[index];
                    final file = File(evidence.filePath);
                    final isVertical = axis == Axis.vertical;

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PhotoViewerPage(
                              filePath: evidence.filePath,
                              title: 'Evidencia - Fila ${evidence.row}',
                            ),
                          ),
                        );
                      },
                      child: Stack(
                        children: [
                          Container(
                            width: isVertical ? double.infinity : 120,
                            height: isVertical ? 160 : double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: evidence.isSynced ? Colors.green.withValues(alpha: 0.5) : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: file.existsSync()
                                  ? Image.file(file, fit: BoxFit.cover)
                                  : Container(
                                      color: Colors.white12,
                                      child: const Icon(LucideIcons.imageOff, color: Colors.white24),
                                    ),
                            ),
                          ),
                          
                          // Badge de Fila
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'F${evidence.row}',
                                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),

                          // Icono de Check Verde (Sincronizado)
                          if (evidence.isSynced)
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(LucideIcons.circleCheck, color: Colors.green, size: 20),
                              ),
                            ),

                          // Botón de eliminar
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: isProcessing
                                  ? () => _blockBackWhileProcessing(context, ref)
                                  : () async {
                                final proceed = await showShadDialog<bool>(
                                  context: context,
                                  builder: (context) => ShadDialog(
                                    title: const Text('Eliminar Evidencia'),
                                    description: const Text('¿Estás seguro de que deseas eliminar esta foto?'),
                                    actions: [
                                      ShadButton.ghost(
                                        onPressed: () => Navigator.pop(context, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      ShadButton.destructive(
                                        onPressed: () => Navigator.pop(context, true),
                                        child: const Text('Eliminar'),
                                      ),
                                    ],
                                  ),
                                );

                                if (proceed == true) {
                                  await ref.read(evidenceProvider.notifier).deleteEvidence(evidence);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.5),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(LucideIcons.trash, color: Colors.redAccent, size: 16),
                              ),
                            ),
                          ),
                        ],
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

  void _showAddInvoiceDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Nuevo Invoice'),
        actions: [
          ShadButton.ghost(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ShadButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                ref.read(invoicesProvider.notifier).addInvoice(controller.text);
                Navigator.pop(context);
              }
            },
            child: const Text('Crear Invoice'),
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
                  placeholder: const Text('Ej: FOLIO-001'),
                  leading: const Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Icon(LucideIcons.fileText, size: 16),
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
