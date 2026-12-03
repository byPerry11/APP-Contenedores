import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:app_contenedores/core/theme/app_theme.dart';
import '../providers/invoices_provider.dart';
import '../providers/containers_provider.dart';
import '../providers/evidence_provider.dart';
import 'home_page.dart';
import '../../domain/models/invoice_model.dart';
import '../../domain/models/container_model.dart';
import '../../../camera/presentation/widgets/barcode_scanner_view.dart';

class InvoicesPage extends ConsumerWidget {
  const InvoicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoicesAsync = ref.watch(invoicesProvider);
    final selectedContainer = ref.watch(selectedContainerProvider);

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: Stack(
        children: [
          // Background accents
          Positioned(
            top: -100,
            right: -100,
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
                  _buildHeader(context, ref, selectedContainer),
                  const SizedBox(height: 40),
                  Expanded(
                    child: invoicesAsync.when(
                      data: (invoices) => _buildInvoiceGrid(context, ref, invoices),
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
              onPressed: () => _showAddInvoiceDialog(context, ref),
              child: const Row(
                children: [
                  Icon(LucideIcons.plus, size: 20),
                  SizedBox(width: 8),
                  Text('Nuevo Invoice'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, ContainerModel? container) {
    final selectedInvoices = ref.watch(invoiceSelectionProvider);

    if (selectedInvoices.isNotEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: AppTheme.glassDecoration(
          opacity: 0.1,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                ShadButton.ghost(
                  onPressed: () => ref.read(invoiceSelectionProvider.notifier).clear(),
                  child: const Icon(LucideIcons.x, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Text(
                  '${selectedInvoices.length} seleccionados',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            ShadButton.destructive(
              onPressed: () => _confirmDeleteInvoices(context, ref, selectedInvoices),
              child: const Row(
                children: [
                  Icon(LucideIcons.trash2, size: 20),
                  SizedBox(width: 8),
                  Text('Eliminar'),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            ShadButton.ghost(
              onPressed: () => Navigator.pop(context),
              child: const Icon(LucideIcons.arrowLeft, size: 32, color: Colors.white),
            ),
            const SizedBox(width: 20),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Contenedor: ${container?.containerId ?? "N/A"}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -1,
                  ),
                ),
                const Text(
                  'Selecciona una factura para capturar evidencia',
                  style: TextStyle(color: Colors.white60, fontSize: 16),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInvoiceGrid(BuildContext context, WidgetRef ref, List<InvoiceModel> invoices) {
    if (invoices.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.clipboardList, size: 64, color: Colors.white.withValues(alpha: 0.1)),
            const SizedBox(height: 16),
            const Text(
              'No hay invoices asociados a este contenedor',
              style: TextStyle(color: Colors.white38),
            ),
          ],
        ),
      );
    }

    final selectedInvoices = ref.watch(invoiceSelectionProvider);

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisExtent: 160,
        crossAxisSpacing: 20,
        mainAxisSpacing: 20,
      ),
      itemCount: invoices.length,
      itemBuilder: (context, index) {
        final invoice = invoices[index];
        final isSelected = selectedInvoices.contains(invoice.id);

        return GestureDetector(
          onLongPress: () {
            ref.read(invoiceSelectionProvider.notifier).toggle(invoice.id);
          },
          onTap: () {
            if (selectedInvoices.isNotEmpty) {
              ref.read(invoiceSelectionProvider.notifier).toggle(invoice.id);
            } else {
              // BUG FIX: Limpiar estados de fila antes de entrar al invoice
              ref.read(selectedInvoiceProvider.notifier).select(invoice);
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
              opacity: isSelected ? 0.2 : 0.05,
              borderRadius: BorderRadius.circular(24),
            ).copyWith(
              border: isSelected ? Border.all(color: Colors.redAccent, width: 2) : null,
            ),
            child: Stack(
              children: [
                Padding(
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
                        child: const Icon(LucideIcons.fileText, color: AppTheme.primaryColor),
                      ),
                      const Spacer(),
                      Text(
                        invoice.number,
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
                        'Estado: ${invoice.status.displayName}',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (isSelected)
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Icon(LucideIcons.circleCheck, color: Colors.green, size: 20),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddInvoiceDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Nuevo Invoice'),
        description: const Text('Escanea el folio o ingrésalo manualmente.'),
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
          width: 400,
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ShadInput(
                controller: controller,
                placeholder: const Text('Folio #000000'),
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
                    Text('Escanear Folio'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDeleteInvoices(BuildContext context, WidgetRef ref, Set<String> selectedInvoices) async {
    // Obtener la cuenta de evidencias sin sincronizar de los invoices seleccionados
    final unsyncedCount = await ref.read(invoicesProvider.notifier).getUnsyncedEvidenceCount(selectedInvoices);

    if (!context.mounted) return;

    showShadDialog(
      context: context,
      builder: (context) => ShadDialog(
        title: const Text('Eliminar Invoices Seleccionados', style: TextStyle(color: Colors.redAccent)),
        description: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('¿Estás seguro de que deseas eliminar los invoices seleccionados y todo su contenido (contenedores, fotos, sesiones)? Esta acción no se puede deshacer.'),
            if (unsyncedCount > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.circleAlert, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '¡Advertencia! Hay $unsyncedCount evidencias en estos invoices que no han sido respaldadas al servidor y se perderán definitivamente.',
                        style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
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
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ShadButton.destructive(
            onPressed: () {
              ref.read(invoicesProvider.notifier).deleteInvoices(selectedInvoices);
              ref.read(invoiceSelectionProvider.notifier).clear(); // Limpiar selección
              Navigator.pop(context);
            },
            child: const Text('Sí, Eliminar Todo'),
          ),
        ],
      ),
    );
  }
}
