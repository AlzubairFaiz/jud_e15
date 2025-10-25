class FeeItem {
  final int? id;
  final int courtId;
  final String name;
  final bool isFixed;
  final double? value;
  final double? defaultValue; // قيمة افتراضية للمبالغ غير الثابتة
  final int itemOrder; // ترتيب البند

  FeeItem({
    this.id,
    required this.courtId,
    required this.name,
    required this.isFixed,
    this.value,
    this.defaultValue,
    this.itemOrder = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'court_id': courtId,
      'name': name,
      'is_fixed': isFixed ? 1 : 0,
      'value': value,
      'default_value': defaultValue,
      'item_order': itemOrder,
    };
  }

  static FeeItem fromMap(Map<String, dynamic> map) {
    return FeeItem(
      id: map['id'],
      courtId: map['court_id'],
      name: map['name'],
      isFixed: map['is_fixed'] == 1,
      value: map['value'],
      defaultValue: map['default_value'],
      itemOrder: map['item_order'] ?? 0,
    );
  }
}
