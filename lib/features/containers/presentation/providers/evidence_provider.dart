import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/evidence_model.dart';

import '../../data/database_helper.dart';
import '../../../camera/application/image_processor.dart';
import '../../../../core/services/storage_mutex.dart';
import 'containers_provider.dart';
import 'invoices_provider.dart';

// Provider que maneja la lista de evidencias para el contenedor seleccionado actualmente
final evidenceProvider = AsyncNotifierProvider<EvidenceNotifier, List<EvidenceModel>>(() {
  return EvidenceNotifier();
});

// Estado para indicar si se está procesando una captura (toma de foto)
final capturingProvider = NotifierProvider<CapturingNotifier, bool>(() {
  return CapturingNotifier();
});

class CapturingNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  
  void set(bool value) => state = value;
}

// Indica si hay evidencias en cola de postprocesado (watermark + DB)
final processingProvider = NotifierProvider<ProcessingNotifier, bool>(() {
  return ProcessingNotifier();
});

class ProcessingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

// Cantidad de evidencias pendientes de procesar
final pendingCountProvider = NotifierProvider<PendingCountNotifier, int>(() {
  return PendingCountNotifier();
});

class PendingCountNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void set(int value) => state = value;
}

// Provider para la fila actual seleccionada
final currentRowProvider = NotifierProvider<CurrentRowNotifier, int>(() {
  return CurrentRowNotifier();
});

class CurrentRowNotifier extends Notifier<int> {
  @override
  int build() {
    // BUG FIX: Al observar el invoice seleccionado, este provider se reiniciará a 1
    // automáticamente cada vez que el invoice cambie o se deseleccione.
    ref.watch(selectedInvoiceProvider);
    return 1;
  }
  
  void set(int value) => state = value;
}

class _PendingCapture {
  final XFile photo;
  final String containerId;
  final String invoiceNumber;
  final String invoiceId;
  final int currentRow;

  _PendingCapture({
    required this.photo,
    required this.containerId,
    required this.invoiceNumber,
    required this.invoiceId,
    required this.currentRow,
  });
}

class EvidenceNotifier extends AsyncNotifier<List<EvidenceModel>> {
  final _dbHelper = DatabaseHelper();
  final List<_PendingCapture> _pendingQueue = [];
  bool _isProcessing = false;

  @override
  Future<List<EvidenceModel>> build() async {
    final selectedInvoice = ref.watch(selectedInvoiceProvider);
    if (selectedInvoice == null) return [];

    final maps = await _dbHelper.queryEvidenceByInvoice(selectedInvoice.id);
    return maps.map((m) => EvidenceModel.fromMap(m)).toList();
  }

  Future<void> captureEvidence(CameraController controller) async {
    final selectedInvoice = ref.read(selectedInvoiceProvider);
    if (selectedInvoice == null || !controller.value.isInitialized) return;

    ref.read(capturingProvider.notifier).set(true);

    try {
      final XFile photo = await controller.takePicture();
      ref.read(capturingProvider.notifier).set(false);

      final String invoiceNumber = selectedInvoice.number;
      final int currentRow = ref.read(currentRowProvider);
      final String containerId = ref.read(selectedContainerProvider)?.containerId ?? "N/A";

      _pendingQueue.add(_PendingCapture(
        photo: photo,
        containerId: containerId,
        invoiceNumber: invoiceNumber,
        invoiceId: selectedInvoice.id,
        currentRow: currentRow,
      ));

      ref.read(processingProvider.notifier).set(true);
      ref.read(pendingCountProvider.notifier).set(_pendingQueue.length);

      if (!_isProcessing) {
        _processQueue();
      }
    } catch (e) {
      debugPrint('Error capturando evidencia: $e');
      ref.read(capturingProvider.notifier).set(false);
    }
  }

  Future<void> _processQueue() async {
    _isProcessing = true;
    while (_pendingQueue.isNotEmpty) {
      final capture = _pendingQueue.removeAt(0);
      ref.read(pendingCountProvider.notifier).set(_pendingQueue.length);
      await storageMutex.execute(() => _processSinglePhoto(capture));
    }
    _isProcessing = false;
    ref.read(processingProvider.notifier).set(false);
    ref.read(pendingCountProvider.notifier).set(0);
  }

  Future<void> _processSinglePhoto(_PendingCapture capture) async {
    try {
      final String processedPath = await ImageProcessor.applyWatermark(
        imageFile: File(capture.photo.path),
        containerId: capture.containerId,
        invoiceNumber: capture.invoiceNumber,
        row: capture.currentRow,
      );

      String? sessionId;
      Map<String, dynamic>? sessionRow;
      final latestSession = await _dbHelper.queryLatestSession(capture.invoiceId);

      if (latestSession != null) {
        sessionId = latestSession['id'];
      } else {
        sessionId = const Uuid().v4();
        sessionRow = {
          'id': sessionId,
          'invoice_id': capture.invoiceId,
          'session_uuid': const Uuid().v4(),
          'device_id': 'tablet-01',
          'timestamp': DateTime.now().toIso8601String(),
        };
      }

      final newEvidence = EvidenceModel(
        id: const Uuid().v4(),
        sessionId: sessionId!,
        filePath: processedPath,
        timestamp: DateTime.now(),
        row: capture.currentRow,
      );

      await _dbHelper.insertEvidenceWithSession(
        evidenceRow: newEvidence.toMap(),
        sessionRow: sessionRow,
      );

      final currentList = state.value ?? [];
      state = AsyncValue.data([newEvidence, ...currentList]);
    } catch (e) {
      debugPrint('Error procesando foto en background: $e');
    }
  }

  Future<void> refresh() async {
    final selectedInvoice = ref.read(selectedInvoiceProvider);
    if (selectedInvoice == null) {
      state = const AsyncValue.data([]);
      return;
    }

    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final maps = await _dbHelper.queryEvidenceByInvoice(selectedInvoice.id);
      return maps.map((m) => EvidenceModel.fromMap(m)).toList();
    });
  }

  Future<void> deleteEvidence(EvidenceModel evidence) async {
    await storageMutex.execute(() async {
      try {
        final file = File(evidence.filePath);
        if (await file.exists()) {
          await file.delete();
        }

        await _dbHelper.deleteEvidence(evidence.id);

        final currentList = state.value ?? [];
        state = AsyncValue.data(currentList.where((e) => e.id != evidence.id).toList());
      } catch (e) {
        debugPrint('Error eliminando evidencia: $e');
      }
    });
  }

  Future<int> clearSyncedSpace() async {
    return storageMutex.execute(() async {
      try {
        final syncedEvidenceMaps = await _dbHelper.querySyncedEvidence();
        final syncedEvidences = syncedEvidenceMaps.map((m) => EvidenceModel.fromMap(m)).toList();

        int deletedCount = 0;

        for (final evidence in syncedEvidences) {
          try {
            final file = File(evidence.filePath);
            if (await file.exists()) {
              await file.delete();
            }
            deletedCount++;
          } catch (e) {
            debugPrint('Error borrando archivo físico en limpieza: ${evidence.filePath}');
          }
        }

        await _dbHelper.deleteAllSyncedEvidence();
        await _dbHelper.cleanEmptyHierarchies();

        ref.invalidate(containersProvider);
        ref.invalidate(invoicesProvider);
        await refresh();

        return deletedCount;
      } catch (e) {
        debugPrint('Error en clearSyncedSpace: $e');
        return 0;
      }
    });
  }
}
