class Report67 {
  final int? id;
  final int reportNumber;
  final int courtId;
  final DateTime createdAt;
  final double totalAmount;
  final int receiptCount;

  Report67({
    this.id,
    required this.reportNumber,
    required this.courtId,
    required this.createdAt,
    required this.totalAmount,
    required this.receiptCount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'report_number': reportNumber,
      'court_id': courtId,
      'created_at': createdAt.toIso8601String(),
      'total_amount': totalAmount,
      'receipt_count': receiptCount,
    };
  }

  static Report67 fromMap(Map<String, dynamic> map) {
    return Report67(
      id: map['id'],
      reportNumber: map['report_number'],
      courtId: map['court_id'],
      createdAt: DateTime.parse(map['created_at']),
      totalAmount: map['total_amount'],
      receiptCount: map['receipt_count'],
    );
  }
}
