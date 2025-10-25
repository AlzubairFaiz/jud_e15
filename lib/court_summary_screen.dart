import 'package:flutter/material.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/models/court_model.dart';
import 'package:jud_e15/models/fee_item_model.dart';
import 'package:jud_e15/models/court_summary_model.dart';

class CourtSummaryScreen extends StatefulWidget {
  const CourtSummaryScreen({super.key});

  @override
  State<CourtSummaryScreen> createState() => _CourtSummaryScreenState();
}

class _CourtSummaryScreenState extends State<CourtSummaryScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  List<CourtSummary> _summaries = [];
  List<Court> _courts = [];
  List<FeeItem> _feeItems = [];
  bool _isLoading = true;

  // دالة إعادة ترتيب التقارير الكلية
  Future<void> _reorderSummaries(int courtId, int oldIndex, int newIndex) async {
    final courtSummaries = _summaries.where((s) => s.courtId == courtId).toList();
    if (oldIndex < newIndex) {
      newIndex -= 1;
    }
    
    final item = courtSummaries.removeAt(oldIndex);
    courtSummaries.insert(newIndex, item);
    
    // تحديث الترتيب في قاعدة البيانات
    final summaryIds = courtSummaries.map((s) => s.id!).toList();
    await _dbHelper.updateCourtSummaryOrder(courtId, summaryIds);
    
    // إعادة تحميل البيانات
    _loadData();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final summaries = await _dbHelper.readCourtSummaries();
      final courts = await _dbHelper.readCourts();
      final feeItems = await _dbHelper.readFeeItems();
      
      setState(() {
        _summaries = summaries;
        _courts = courts;
        _feeItems = feeItems;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ في تحميل البيانات: $e')),
        );
      }
    }
  }

  Future<void> _showAddSummaryDialog() async {
    await showDialog(
      context: context,
      builder: (context) => _AddSummaryDialog(
        courts: _courts,
        feeItems: _feeItems,
        onSummaryAdded: _loadData,
      ),
    );
  }

  Future<void> _showEditSummaryDialog(CourtSummary summary) async {
    await showDialog(
      context: context,
      builder: (context) => _AddSummaryDialog(
        courts: _courts,
        feeItems: _feeItems,
        summary: summary,
        onSummaryAdded: _loadData,
      ),
    );
  }

  Future<void> _deleteSummary(CourtSummary summary) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد حذف التقرير الكلي "${summary.revenueName}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _dbHelper.deleteCourtSummary(summary.id!);
        _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حذف التقرير الكلي بنجاح')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('خطأ في حذف التقرير الكلي: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التقرير الكلي'),
        backgroundColor: const Color(0xFF8B4513),
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _summaries.isEmpty
              ? const Center(
                  child: Text(
                    'لا توجد تقارير كلية',
                    style: TextStyle(fontSize: 18),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _summaries.length,
                  onReorder: (oldIndex, newIndex) {
                    // تجميع التقارير حسب المحكمة
                    final courtGroups = <int, List<CourtSummary>>{};
                    for (final summary in _summaries) {
                      courtGroups.putIfAbsent(summary.courtId, () => []).add(summary);
                    }
                    
                    // العثور على المحكمة المناسبة
                    final summary = _summaries[oldIndex];
                    final courtSummaries = courtGroups[summary.courtId]!;
                    final courtOldIndex = courtSummaries.indexOf(summary);
                    
                    _reorderSummaries(summary.courtId, courtOldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final summary = _summaries[index];
                    return Card(
                      key: ValueKey(summary.id),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.drag_handle),
                        title: Text(summary.revenueName),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('المحكمة: ${summary.courtName}'),
                            Text('النوع: ${summary.revenueType == 'single' ? 'بند واحد' : 'بنود متعددة'}'),
                            if (summary.revenueType == 'single')
                              Text('البند: ${_getFeeItemName(summary.singleFeeItemId)}')
                            else
                              Text('البنود: ${summary.multipleFeeItemNames ?? ''}'),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: () => _showEditSummaryDialog(summary),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () => _deleteSummary(summary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddSummaryDialog,
        backgroundColor: const Color(0xFF8B4513),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  String _getFeeItemName(int? feeItemId) {
    if (feeItemId == null) return 'غير محدد';
    final feeItem = _feeItems.firstWhere(
      (item) => item.id == feeItemId,
      orElse: () => FeeItem(id: 0, name: 'غير موجود', courtId: 0, isFixed: false),
    );
    return feeItem.name;
  }
}

class _AddSummaryDialog extends StatefulWidget {
  final List<Court> courts;
  final List<FeeItem> feeItems;
  final CourtSummary? summary;
  final VoidCallback onSummaryAdded;

  const _AddSummaryDialog({
    required this.courts,
    required this.feeItems,
    this.summary,
    required this.onSummaryAdded,
  });

  @override
  State<_AddSummaryDialog> createState() => _AddSummaryDialogState();
}

class _AddSummaryDialogState extends State<_AddSummaryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _revenueNameController = TextEditingController();
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Court? _selectedCourt;
  String _revenueType = 'single';
  FeeItem? _selectedSingleFeeItem;
  List<FeeItem> _selectedMultipleFeeItems = [];

  @override
  void initState() {
    super.initState();
    if (widget.summary != null) {
      _revenueNameController.text = widget.summary!.revenueName;
      _selectedCourt = widget.courts.firstWhere(
        (court) => court.id == widget.summary!.courtId,
      );
      _revenueType = widget.summary!.revenueType;
      
      if (_revenueType == 'single' && widget.summary!.singleFeeItemId != null) {
        _selectedSingleFeeItem = widget.feeItems.firstWhere(
          (item) => item.id == widget.summary!.singleFeeItemId,
        );
      } else if (_revenueType == 'multiple' && widget.summary!.multipleFeeItemIds != null) {
        final ids = widget.summary!.multipleFeeItemIds!.split(',').map(int.parse).toList();
        _selectedMultipleFeeItems = widget.feeItems.where((item) => ids.contains(item.id)).toList();
      }
    }
  }

  @override
  void dispose() {
    _revenueNameController.dispose();
    super.dispose();
  }

  List<FeeItem> get _availableFeeItems {
    if (_selectedCourt == null) return [];
    return widget.feeItems.where((item) => item.courtId == _selectedCourt!.id).toList();
  }

  Future<void> _saveSummary() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCourt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار المحكمة')),
      );
      return;
    }

    if (_revenueType == 'single' && _selectedSingleFeeItem == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار البند')),
      );
      return;
    }

    if (_revenueType == 'multiple' && _selectedMultipleFeeItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار البنود')),
      );
      return;
    }

    try {
      final summary = CourtSummary(
        id: widget.summary?.id,
        courtId: _selectedCourt!.id!,
        courtName: _selectedCourt!.name,
        revenueName: _revenueNameController.text.trim(),
        revenueType: _revenueType,
        singleFeeItemId: _revenueType == 'single' ? _selectedSingleFeeItem!.id : null,
        multipleFeeItemIds: _revenueType == 'multiple' 
            ? _selectedMultipleFeeItems.map((item) => item.id).join(',')
            : null,
        multipleFeeItemNames: _revenueType == 'multiple'
            ? _selectedMultipleFeeItems.map((item) => item.name).join(', ')
            : null,
        createdAt: widget.summary?.createdAt ?? DateTime.now(),
        displayOrder: widget.summary?.displayOrder ?? 0,
      );

      if (widget.summary == null) {
        await _dbHelper.createCourtSummary(summary);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إضافة التقرير الكلي بنجاح')),
        );
      } else {
        await _dbHelper.updateCourtSummary(summary);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تحديث التقرير الكلي بنجاح')),
        );
      }

      Navigator.of(context).pop();
      widget.onSummaryAdded();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ في حفظ التقرير الكلي: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.summary == null ? 'إضافة تقرير كلي' : 'تعديل تقرير كلي'),
      content: SizedBox(
        width: double.maxFinite,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<Court>(
                  value: _selectedCourt,
                  decoration: const InputDecoration(
                    labelText: 'المحكمة',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.courts.map((court) {
                    return DropdownMenuItem(
                      value: court,
                      child: Text(court.name),
                    );
                  }).toList(),
                  onChanged: (court) {
                    setState(() {
                      _selectedCourt = court;
                      _selectedSingleFeeItem = null;
                      _selectedMultipleFeeItems.clear();
                    });
                  },
                  validator: (value) => value == null ? 'يرجى اختيار المحكمة' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _revenueNameController,
                  decoration: const InputDecoration(
                    labelText: 'اسم الإيراد',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'يرجى إدخال اسم الإيراد';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _revenueType,
                  decoration: const InputDecoration(
                    labelText: 'نوع القيمة',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'single', child: Text('بند واحد')),
                    DropdownMenuItem(value: 'multiple', child: Text('بنود متعددة')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _revenueType = value!;
                      _selectedSingleFeeItem = null;
                      _selectedMultipleFeeItems.clear();
                    });
                  },
                ),
                const SizedBox(height: 16),
                if (_revenueType == 'single') ...[
                  DropdownButtonFormField<FeeItem>(
                    value: _selectedSingleFeeItem,
                    decoration: const InputDecoration(
                      labelText: 'البند',
                      border: OutlineInputBorder(),
                    ),
                    items: _availableFeeItems.map((item) {
                      return DropdownMenuItem(
                        value: item,
                        child: Text(item.name),
                      );
                    }).toList(),
                    onChanged: (item) {
                      setState(() {
                        _selectedSingleFeeItem = item;
                      });
                    },
                    validator: (value) => value == null ? 'يرجى اختيار البند' : null,
                  ),
                ] else ...[
                  Text(
                    'البنود المتاحة:',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  ..._availableFeeItems.map((item) {
                    final isSelected = _selectedMultipleFeeItems.contains(item);
                    return CheckboxListTile(
                      title: Text(item.name),
                      value: isSelected,
                      onChanged: (selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedMultipleFeeItems.add(item);
                          } else {
                            _selectedMultipleFeeItems.remove(item);
                          }
                        });
                      },
                    );
                  }).toList(),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          onPressed: _saveSummary,
          child: Text(widget.summary == null ? 'إضافة' : 'تحديث'),
        ),
      ],
    );
  }
}
