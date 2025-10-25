class Receipt {
  final int? id;
  final int receiptNumber;
  final int courtId;
  final String receivedFrom;
  final String? notes;
  final DateTime createdAt;
  final bool isCancelled;
  final bool isApproved; // حقل جديد للإيصالات المعتمدة

  Receipt({
    this.id,
    required this.receiptNumber,
    required this.courtId,
    required this.receivedFrom,
    this.notes,
    required this.createdAt,
    this.isCancelled = false,
    this.isApproved = false, // قيمة افتراضية
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'receipt_number': receiptNumber,
      'court_id': courtId,
      'received_from': receivedFrom,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'is_cancelled': isCancelled ? 1 : 0,
      'is_approved': isApproved ? 1 : 0, // حقل جديد
    };
  }

  static Receipt fromMap(Map<String, dynamic> map) {
    return Receipt(
      id: map['id'],
      receiptNumber: map['receipt_number'],
      courtId: map['court_id'],
      receivedFrom: map['received_from'],
      notes: map['notes'],
      createdAt: DateTime.parse(map['created_at']),
      isCancelled: map['is_cancelled'] == 1,
      isApproved: map['is_approved'] == 1, // حقل جديد
    );
  }
}
