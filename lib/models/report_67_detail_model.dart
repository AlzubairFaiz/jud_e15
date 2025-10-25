class Report67Detail {
  final int? id;
  final int report67Id;
  final int receiptId;
  final int receiptNumber;
  final String receivedFrom;
  final String? notes;
  final DateTime createdAt;
  final bool isCancelled;
  final double totalAmount;

  Report67Detail({
    this.id,
    required this.report67Id,
    required this.receiptId,
    required this.receiptNumber,
    required this.receivedFrom,
    this.notes,
    required this.createdAt,
    this.isCancelled = false,
    required this.totalAmount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'report_67_id': report67Id,
      'receipt_id': receiptId,
      'receipt_number': receiptNumber,
      'received_from': receivedFrom,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'is_cancelled': isCancelled ? 1 : 0,
      'total_amount': totalAmount,
    };
  }

  static Report67Detail fromMap(Map<String, dynamic> map) {
    return Report67Detail(
      id: map['id'],
      report67Id: map['report_67_id'],
      receiptId: map['receipt_id'],
      receiptNumber: map['receipt_number'],
      receivedFrom: map['received_from'],
      notes: map['notes'],
      createdAt: DateTime.parse(map['created_at']),
      isCancelled: map['is_cancelled'] == 1,
      totalAmount: map['total_amount'],
    );
  }
}
