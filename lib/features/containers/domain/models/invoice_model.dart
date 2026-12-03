
enum InvoiceStatus { pending, inProgress, completed }

extension InvoiceStatusExtension on InvoiceStatus {
  String get displayName {
    switch (this) {
      case InvoiceStatus.pending:
        return 'Pendiente';
      case InvoiceStatus.inProgress:
        return 'En Proceso';
      case InvoiceStatus.completed:
        return 'Completado';
    }
  }
}

class InvoiceModel {
  final String id;
  final String number; // Folio/Número de Factura
  final String containerId; // Vinculación con Contenedor
  final InvoiceStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  InvoiceModel({
    required this.id,
    required this.number,
    required this.containerId,
    this.status = InvoiceStatus.pending,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'number': number,
      'container_id': containerId,
      'status': status.name,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory InvoiceModel.fromMap(Map<String, dynamic> map) {
    return InvoiceModel(
      id: map['id'],
      number: map['number'],
      containerId: map['container_id'] ?? '',
      status: _parseStatus(map['status']),
      createdAt: DateTime.parse(map['created_at']),
      updatedAt: DateTime.parse(map['updated_at']),
    );
  }

  static InvoiceStatus _parseStatus(String status) {
    return InvoiceStatus.values.firstWhere(
      (e) => e.name == status,
      orElse: () => InvoiceStatus.pending,
    );
  }
}
