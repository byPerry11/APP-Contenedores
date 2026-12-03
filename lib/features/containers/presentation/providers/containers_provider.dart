import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/models/container_model.dart';
import '../../data/database_helper.dart';

// Provider para la lista de contenedores filtrados por Factura
final containersProvider = AsyncNotifierProvider<ContainersNotifier, List<ContainerModel>>(() {
  return ContainersNotifier();
});

class ContainersNotifier extends AsyncNotifier<List<ContainerModel>> {
  final _dbHelper = DatabaseHelper();

  @override
  Future<List<ContainerModel>> build() async {
    final maps = await _dbHelper.queryAllContainers();
    return maps.map((m) => ContainerModel.fromMap(m)).toList();
  }

  Future<void> addContainer(String containerId) async {
    state = const AsyncValue.loading();
    
    final newContainer = ContainerModel(
      id: const Uuid().v4(),
      containerId: containerId,
      status: ContainerStatus.pending,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await _dbHelper.insertContainer(newContainer.toMap());
    
    // Recargar la lista completa
    state = await AsyncValue.guard(() async {
      final maps = await _dbHelper.queryAllContainers();
      return maps.map((m) => ContainerModel.fromMap(m)).toList();
    });
  }

  Future<void> deleteContainers(List<String> containerIds) async {
    state = const AsyncValue.loading();
    await _dbHelper.deleteContainersAndData(containerIds);
    ref.invalidateSelf();
    await future;
  }

  Future<bool> hasUnsyncedEvidence(List<String> containerIds) async {
    final count = await _dbHelper.queryUnsyncedCountForContainers(containerIds);
    return count > 0;
  }
}

// Provider para manejar la selección múltiple de contenedores
final containerSelectionProvider = NotifierProvider<ContainerSelectionNotifier, Set<String>>(() {
  return ContainerSelectionNotifier();
});

class ContainerSelectionNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};
  
  void toggle(String id) {
    final newState = Set<String>.from(state);
    if (newState.contains(id)) {
      newState.remove(id);
    } else {
      newState.add(id);
    }
    state = newState;
  }
  
  void clear() => state = {};
  
  void select(String id) {
    state = {...state, id};
  }
}

// Provider para el contenedor seleccionado actualmente
final selectedContainerProvider = NotifierProvider<SelectedContainerNotifier, ContainerModel?>(() {
  return SelectedContainerNotifier();
});

class SelectedContainerNotifier extends Notifier<ContainerModel?> {
  @override
  ContainerModel? build() => null;
  
  void set(ContainerModel? container) => state = container;
}
