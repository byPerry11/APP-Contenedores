

enum ContainerStatus { pending, inProgress, completed }

extension ContainerStatusExtension on ContainerStatus {
  String get displayName {
    switch (this) {
      case ContainerStatus.pending:
        return 'Pendiente';
      case ContainerStatus.inProgress:
        return 'En Proceso';
      case ContainerStatus.completed:
        return 'Completado';
    }
  }
}

class ContainerModel {
  final String id;
  final String containerId; // Manual or Scanned ID
  final ContainerStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  ContainerModel({
    required this.id,
    required this.containerId,
    this.status = ContainerStatus.pending,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'container_id': containerId,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory ContainerModel.fromMap(Map<String, dynamic> map) {
    return ContainerModel(
      id: map['id'],
      containerId: map['container_id'],
      status: _parseStatus(map['status']),
      createdAt: DateTime.parse(map['created_at']),
      updatedAt: DateTime.parse(map['updated_at']),
    );
  }

  static ContainerStatus _parseStatus(String status) {
    return ContainerStatus.values.firstWhere(
      (e) => e.name == status,
      orElse: () => ContainerStatus.pending,
    );
  }
}

class SessionModel {
  final String id;
  final String containerId;
  final String sessionUuid;
  final String deviceId;
  final DateTime timestamp;

  SessionModel({
    required this.id,
    required this.containerId,
    required this.sessionUuid,
    required this.deviceId,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'container_id': containerId,
      'session_uuid': sessionUuid,
      'device_id': deviceId,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory SessionModel.fromMap(Map<String, dynamic> map) {
    return SessionModel(
      id: map['id'],
      containerId: map['container_id'],
      sessionUuid: map['session_uuid'],
      deviceId: map['device_id'],
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}
