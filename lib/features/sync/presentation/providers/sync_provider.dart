import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_contenedores/features/settings/presentation/providers/settings_provider.dart';
import 'package:app_contenedores/features/sync/application/sync_service.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncState {
  final SyncStatus status;
  final String? lastError;
  final int totalSynced;

  SyncState({
    required this.status,
    this.lastError,
    this.totalSynced = 0,
  });

  SyncState copyWith({
    SyncStatus? status,
    String? lastError,
    int? totalSynced,
  }) {
    return SyncState(
      status: status ?? this.status,
      lastError: lastError,
      totalSynced: totalSynced ?? this.totalSynced,
    );
  }
}

class SyncNotifier extends Notifier<SyncState> {
  final SyncService _service = SyncService();

  @override
  SyncState build() {
    return SyncState(status: SyncStatus.idle);
  }

  Future<void> performSync() async {
    final settings = ref.read(settingsProvider);
    
    // Verificar si el modo de red está activo
    if (!settings.isNetworkEnabled) {
      state = state.copyWith(
        status: SyncStatus.error, 
        lastError: 'Modo local activo. Activa la red en Ajustes para sincronizar.',
      );
      return;
    }
    
    if (settings.networkPath.isEmpty) {
      state = state.copyWith(status: SyncStatus.error, lastError: 'Configura la ruta de red primero');
      return;
    }

    state = state.copyWith(status: SyncStatus.syncing);

    final success = await _service.syncPendingEvidence(settings);

    if (success) {
      await ref.read(settingsProvider.notifier).updateLastSync();
      state = state.copyWith(status: SyncStatus.success);
      
      // Regresar a idle después de unos segundos
      Future.delayed(const Duration(seconds: 3), () {
        if (state.status == SyncStatus.success) {
          state = state.copyWith(status: SyncStatus.idle);
        }
      });
    } else {
      state = state.copyWith(status: SyncStatus.error, lastError: 'Error en conexión SMB o transferencia');
    }
  }
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(() {
  return SyncNotifier();
});
