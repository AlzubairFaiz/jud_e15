import 'package:jud_e15/models/receipt_model.dart';

class ReceiptWithCourt {
  final Receipt receipt;
  final String courtName;
  final double totalAmount;

  ReceiptWithCourt({
    required this.receipt,
    required this.courtName,
    required this.totalAmount,
  });
}
