import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/invoice_model.dart';
import '../../data/database_helper.dart';
import 'containers_provider.dart';

final invoicesProvider = AsyncNotifierProvider<InvoicesNotifier, List<InvoiceModel>>(() {
  return InvoicesNotifier();
});

class InvoicesNotifier extends AsyncNotifier<List<InvoiceModel>> {
  final _dbHelper = DatabaseHelper();

  @override
  Future<List<InvoiceModel>> build() async {
    final selectedContainer = ref.watch(selectedContainerProvider);
    if (selectedContainer == null) return [];

    final maps = await _dbHelper.queryInvoicesByContainer(selectedContainer.id);
    return maps.map((m) => InvoiceModel.fromMap(m)).toList();
  }

  Future<void> addInvoice(String number) async {
    final selectedContainer = ref.read(selectedContainerProvider);
    if (selectedContainer == null) return;

    try {
      state = const AsyncValue.loading();
      
      final newInvoice = InvoiceModel(
        id: const Uuid().v4(),
        number: number,
        containerId: selectedContainer.id,
        status: InvoiceStatus.pending,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _dbHelper.insertInvoice(newInvoice.toMap());
      
      ref.invalidateSelf();
      await future;
    } catch (e, stack) {
      debugPrint('Error en addInvoice: $e');
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> resetApp() async {
    try {
      state = const AsyncValue.loading();
      await _dbHelper.resetDatabase();
      
      // Limpiar estados relacionados
      ref.read(invoiceSelectionProvider.notifier).clear();
      ref.read(selectedInvoiceProvider.notifier).select(null);
      
      // Forzar recarga completa
      ref.invalidateSelf();
    } catch (e, stack) {
      debugPrint('Error en resetApp: $e');
      state = AsyncValue.error(e, stack);
    }
  }

  Future<int> getUnsyncedEvidenceCount(Set<String> invoiceIds) async {
    final evidenceMaps = await _dbHelper.queryEvidenceForInvoices(invoiceIds.toList());
    return evidenceMaps.where((e) => e['is_synced'] == 0).length;
  }

  Future<void> deleteInvoices(Set<String> invoiceIds) async {
    if (invoiceIds.isEmpty) return;

    // Copiar IDs para evitar problemas de referencia si se limpia la selección simultáneamente
    final idsList = invoiceIds.toList();

    try {
      state = const AsyncValue.loading();
      
      // 1. Obtener todas las evidencias a borrar
      final evidenceMaps = await _dbHelper.queryEvidenceForInvoices(idsList);
      
      // 2. Borrar archivos físicos (en paralelo para mayor velocidad)
      await Future.wait(evidenceMaps.map((eMap) async {
        try {
          final filePath = eMap['file_path'] as String?;
          if (filePath != null) {
            final file = File(filePath);
            if (await file.exists()) {
              await file.delete();
            }
          }
        } catch (e) {
          debugPrint('Error borrando archivo de evidencia físico: $e');
        }
      }));

      // 3. Borrar registros de la base de datos (cascada manual en transacción)
      await _dbHelper.deleteInvoicesAndData(idsList);

      // 4. Si el invoice seleccionado actualmente fue borrado, deseleccionarlo
      final currentSelected = ref.read(selectedInvoiceProvider);
      if (currentSelected != null && idsList.contains(currentSelected.id)) {
        ref.read(selectedInvoiceProvider.notifier).select(null);
      }

      // 5. Refrescar estado invalidando el provider (esto activará build())
      ref.invalidateSelf();
      
      // Esperar a que la invalidación termine para asegurar que el estado sea DATA
      await future;
      
    } catch (e, stack) {
      debugPrint('Error en deleteInvoices: $e');
      state = AsyncValue.error(e, stack);
    }
  }
}

class InvoiceSelectionNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  void toggle(String id) {
    if (state.contains(id)) {
      state = <String>{...state}..remove(id);
    } else {
      state = <String>{...state, id};
    }
  }

  void clear() => state = <String>{};
}

final invoiceSelectionProvider = NotifierProvider<InvoiceSelectionNotifier, Set<String>>(() {
  return InvoiceSelectionNotifier();
});

final selectedInvoiceProvider = NotifierProvider<SelectedInvoiceNotifier, InvoiceModel?>(() {
  return SelectedInvoiceNotifier();
});

class SelectedInvoiceNotifier extends Notifier<InvoiceModel?> {
  @override
  InvoiceModel? build() => null;
  
  void select(InvoiceModel? invoice) => state = invoice;
}
