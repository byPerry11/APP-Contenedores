import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:app_contenedores/core/services/saf_channel.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:app_contenedores/features/sync/application/transfer_service.dart';
import 'package:app_contenedores/features/containers/data/database_helper.dart';

enum TransferStatus { idle, picking, confirming, transferring, success, error }

class TransferState {
  final TransferStatus status;
  final int currentFile;
  final int totalFiles;
  final String? targetPath;       // URI SAF o path del filesystem
  final String? displayName;      // Nombre legible del destino
  final String? errorMessage;
  final String? currentFileName;
  final double progress;          // 0.0 - 1.0
  final int? transferredCount;

  const TransferState({
    this.status = TransferStatus.idle,
    this.currentFile = 0,
    this.totalFiles = 0,
    this.targetPath,
    this.displayName,
    this.errorMessage,
    this.currentFileName,
    this.progress = 0.0,
    this.transferredCount,
  });

  TransferState copyWith({
    TransferStatus? status,
    int? currentFile,
    int? totalFiles,
    String? targetPath,
    String? displayName,
    String? errorMessage,
    String? currentFileName,
    double? progress,
    int? transferredCount,
  }) {
    return TransferState(
      status: status ?? this.status,
      currentFile: currentFile ?? this.currentFile,
      totalFiles: totalFiles ?? this.totalFiles,
      targetPath: targetPath ?? this.targetPath,
      displayName: displayName ?? this.displayName,
      errorMessage: errorMessage,
      currentFileName: currentFileName ?? this.currentFileName,
      progress: progress ?? this.progress,
      transferredCount: transferredCount ?? this.transferredCount,
    );
  }
}

class TransferNotifier extends Notifier<TransferState> {
  final TransferService _service = TransferService();
  final DatabaseHelper _db = DatabaseHelper();

  @override
  TransferState build() => const TransferState();

  /// Inicia el flujo de selección de destino.
  ///
  /// En Android: usa SAF (Storage Access Framework) a través del
  /// MethodChannel nativo, que es la ÚNICA forma de escribir a USB/OTG.
  Future<void> pickDestination() async {
    state = state.copyWith(status: TransferStatus.picking);

    try {
      // 1. Verificar permisos de almacenamiento base
      if (Platform.isAndroid) {
        await _ensureStoragePermission();
      }

      // 2. Verificar evidencias pendientes
      final pendingCount = await _db.queryPendingEvidenceCount();
      if (pendingCount == 0) {
        state = state.copyWith(
          status: TransferStatus.error,
          errorMessage: 'No hay evidencias pendientes para transferir.',
        );
        return;
      }

      // 3. Abrir selector SAF nativo (funciona con USB, SD, interno)
      debugPrint('[Transfer] Abriendo selector SAF...');
      final result = await SafChannel.pickDirectory();

      if (result == null) {
        debugPrint('[Transfer] Usuario canceló la selección.');
        state = const TransferState();
        return;
      }

      debugPrint('[Transfer] Destino SAF: ${result.displayName} → ${result.uri}');

      // 4. Guardar el URI para futuras transferencias
      await ref.read(settingsProvider.notifier).setLastExternalPath(result.uri);
      await ref.read(settingsProvider.notifier).setLastExternalDisplayName(result.displayName);

      // 5. Ir a confirmación
      state = state.copyWith(
        status: TransferStatus.confirming,
        targetPath: result.uri,
        displayName: result.displayName,
        totalFiles: pendingCount,
      );
    } catch (e) {
      debugPrint('[Transfer] Error al seleccionar destino: $e');
      state = state.copyWith(
        status: TransferStatus.error,
        errorMessage: 'Error al seleccionar destino: $e',
      );
    }
  }

  /// Usa el URI SAF persistido (última selección guardada) directamente.
  Future<void> useLastPath() async {
    state = state.copyWith(status: TransferStatus.picking);

    try {
      final settings = ref.read(settingsProvider);
      final lastUri = settings.lastExternalPath;
      final lastDisplayName = settings.lastExternalDisplayName;

      if (lastUri.isEmpty) {
        await pickDestination();
        return;
      }

      // Verificar que el URI sigue siendo accesible
      final hasAccess = await SafChannel.checkUriAccess(lastUri);
      if (!hasAccess) {
        debugPrint('[Transfer] URI guardado ya no es accesible: $lastUri');
        state = state.copyWith(
          status: TransferStatus.error,
          errorMessage: 'El destino "$lastDisplayName" ya no es accesible. '
              'Reconecta el dispositivo y selecciona la carpeta nuevamente.',
        );
        return;
      }

      // Verificar evidencias pendientes
      final pendingCount = await _db.queryPendingEvidenceCount();
      if (pendingCount == 0) {
        state = state.copyWith(
          status: TransferStatus.error,
          errorMessage: 'No hay evidencias pendientes para transferir.',
        );
        return;
      }

      debugPrint('[Transfer] Usando URI guardado: $lastDisplayName');
      state = state.copyWith(
        status: TransferStatus.confirming,
        targetPath: lastUri,
        displayName: lastDisplayName,
        totalFiles: pendingCount,
      );
    } catch (e) {
      state = state.copyWith(
        status: TransferStatus.error,
        errorMessage: 'Error: $e',
      );
    }
  }

  /// Confirma y ejecuta la transferencia usando SAF.
  Future<void> confirmAndExecute() async {
    if (state.targetPath == null) return;

    final settings = ref.read(settingsProvider);
    state = state.copyWith(status: TransferStatus.transferring, progress: 0.0);

    // Usar transferViaSaf (MethodChannel → Kotlin → ContentResolver)
    final result = await _service.transferViaSaf(
      safUri: state.targetPath!,
      deviceId: settings.deviceId,
      displayName: state.displayName ?? 'Externo',
      onProgress: (current, total, fileName) {
        state = state.copyWith(
          currentFile: current,
          totalFiles: total,
          currentFileName: fileName,
          progress: total > 0 ? current / total : 0.0,
        );
      },
    );

    // Manejar resultado
    if (result.errorDetail != null && result.totalTransferred == 0) {
      state = state.copyWith(
        status: TransferStatus.error,
        errorMessage: result.errorDetail,
      );
    } else if (result.totalTransferred > 0) {
      state = state.copyWith(
        status: TransferStatus.success,
        transferredCount: result.totalTransferred,
        progress: 1.0,
      );
    } else {
      state = state.copyWith(
        status: TransferStatus.error,
        errorMessage: result.errorDetail ?? 'No se pudieron transferir los archivos.',
      );
    }
  }

  /// Cancela y resetea el estado.
  void cancel() {
    state = const TransferState();
  }

  /// Resetear a idle después de mostrar resultado.
  void reset() {
    state = const TransferState();
  }

  // ─── Helpers privados ───────────────────────────────────────────

  Future<void> _ensureStoragePermission() async {
    final manageStatus = await Permission.manageExternalStorage.status;
    debugPrint('[Permisos] MANAGE_EXTERNAL_STORAGE: $manageStatus');

    if (!manageStatus.isGranted) {
      final result = await Permission.manageExternalStorage.request();
      debugPrint('[Permisos] Resultado: $result');

      if (!result.isGranted && (result.isPermanentlyDenied || result.isDenied)) {
        await openAppSettings();
      }
    }

    // Fallback para Android < 11
    final storageStatus = await Permission.storage.status;
    if (!storageStatus.isGranted) {
      await Permission.storage.request();
    }
  }
}

final transferProvider = NotifierProvider<TransferNotifier, TransferState>(() {
  return TransferNotifier();
});
