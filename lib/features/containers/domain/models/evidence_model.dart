class EvidenceModel {
  final String id;
  final String sessionId;
  final String filePath;
  final DateTime timestamp;
  final bool isSynced;
  final int row;

  EvidenceModel({
    required this.id,
    required this.sessionId,
    required this.filePath,
    required this.timestamp,
    this.isSynced = false,
    this.row = 1,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'file_path': filePath,
      'timestamp': timestamp.toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
      'row_index': row,
    };
  }

  factory EvidenceModel.fromMap(Map<String, dynamic> map) {
    return EvidenceModel(
      id: map['id'],
      sessionId: map['session_id'],
      filePath: map['file_path'],
      timestamp: DateTime.parse(map['timestamp']),
      isSynced: map['is_synced'] == 1,
      row: map['row_index'] ?? 1,
    );
  }
}
