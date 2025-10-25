class CourtSummary {
  final int? id;
  final int courtId;
  final String courtName;
  final String revenueName;
  final String revenueType; // 'single' or 'multiple'
  final int? singleFeeItemId; // للبند الواحد
  final String? multipleFeeItemIds; // للبنود المتعددة (JSON array)
  final String? multipleFeeItemNames; // أسماء البنود المتعددة للعرض
  final DateTime createdAt;
  final int displayOrder; // ترتيب العرض

  CourtSummary({
    this.id,
    required this.courtId,
    required this.courtName,
    required this.revenueName,
    required this.revenueType,
    this.singleFeeItemId,
    this.multipleFeeItemIds,
    this.multipleFeeItemNames,
    required this.createdAt,
    this.displayOrder = 0,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'court_id': courtId,
      'court_name': courtName,
      'revenue_name': revenueName,
      'revenue_type': revenueType,
      'single_fee_item_id': singleFeeItemId,
      'multiple_fee_item_ids': multipleFeeItemIds,
      'multiple_fee_item_names': multipleFeeItemNames,
      'created_at': createdAt.toIso8601String(),
      'display_order': displayOrder,
    };
  }

  factory CourtSummary.fromMap(Map<String, dynamic> map) {
    return CourtSummary(
      id: map['id'],
      courtId: map['court_id'],
      courtName: map['court_name'],
      revenueName: map['revenue_name'],
      revenueType: map['revenue_type'],
      singleFeeItemId: map['single_fee_item_id'],
      multipleFeeItemIds: map['multiple_fee_item_ids'],
      multipleFeeItemNames: map['multiple_fee_item_names'],
      createdAt: DateTime.parse(map['created_at']),
      displayOrder: map['display_order'] ?? 0,
    );
  }

  CourtSummary copyWith({
    int? id,
    int? courtId,
    String? courtName,
    String? revenueName,
    String? revenueType,
    int? singleFeeItemId,
    String? multipleFeeItemIds,
    String? multipleFeeItemNames,
    DateTime? createdAt,
    int? displayOrder,
  }) {
    return CourtSummary(
      id: id ?? this.id,
      courtId: courtId ?? this.courtId,
      courtName: courtName ?? this.courtName,
      revenueName: revenueName ?? this.revenueName,
      revenueType: revenueType ?? this.revenueType,
      singleFeeItemId: singleFeeItemId ?? this.singleFeeItemId,
      multipleFeeItemIds: multipleFeeItemIds ?? this.multipleFeeItemIds,
      multipleFeeItemNames: multipleFeeItemNames ?? this.multipleFeeItemNames,
      createdAt: createdAt ?? this.createdAt,
      displayOrder: displayOrder ?? this.displayOrder,
    );
  }
}
