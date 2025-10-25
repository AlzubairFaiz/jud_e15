class ReceiptDetail {
  final int? id;
  final int receiptId;
  final String feeItemName;
  final double amount;

  ReceiptDetail({
    this.id,
    required this.receiptId,
    required this.feeItemName,
    required this.amount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'receipt_id': receiptId,
      'fee_item_name': feeItemName,
      'amount': amount,
    };
  }

  static ReceiptDetail fromMap(Map<String, dynamic> map) {
    return ReceiptDetail(
      id: map['id'],
      receiptId: map['receipt_id'],
      feeItemName: map['fee_item_name'],
      amount: map['amount'],
    );
  }
}
