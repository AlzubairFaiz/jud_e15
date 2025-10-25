class Report67FeeDetail {
  final int? id;
  final int report67Id;
  final int receiptId;
  final String feeItemName;
  final double amount;

  Report67FeeDetail({
    this.id,
    required this.report67Id,
    required this.receiptId,
    required this.feeItemName,
    required this.amount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'report_67_id': report67Id,
      'receipt_id': receiptId,
      'fee_item_name': feeItemName,
      'amount': amount,
    };
  }

  static Report67FeeDetail fromMap(Map<String, dynamic> map) {
    return Report67FeeDetail(
      id: map['id'],
      report67Id: map['report_67_id'],
      receiptId: map['receipt_id'],
      feeItemName: map['fee_item_name'],
      amount: map['amount'],
    );
  }
}
