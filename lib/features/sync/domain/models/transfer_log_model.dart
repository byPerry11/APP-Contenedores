/// Modelo que representa un registro de transferencia de evidencias
/// a almacenamiento externo o sincronización SMB.
class TransferLogModel {
  final String id;
  final String destinationPath;
  final int fileCount;
  final String transferType; // 'external' | 'smb'
  final DateTime timestamp;
  final String deviceId;

  TransferLogModel({
    required this.id,
    required this.destinationPath,
    required this.fileCount,
    required this.transferType,
    required this.timestamp,
    required this.deviceId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'destination_path': destinationPath,
      'file_count': fileCount,
      'transfer_type': transferType,
      'timestamp': timestamp.toIso8601String(),
      'device_id': deviceId,
    };
  }

  factory TransferLogModel.fromMap(Map<String, dynamic> map) {
    return TransferLogModel(
      id: map['id'],
      destinationPath: map['destination_path'],
      fileCount: map['file_count'],
      transferType: map['transfer_type'],
      timestamp: DateTime.parse(map['timestamp']),
      deviceId: map['device_id'],
    );
  }
}
