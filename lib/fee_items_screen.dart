import 'package:flutter/material.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/models/court_model.dart';
import 'package:jud_e15/models/fee_item_model.dart';
import 'package:jud_e15/utils/amount_formatter.dart';

class FeeItemsScreen extends StatefulWidget {
  const FeeItemsScreen({super.key});

  @override
  State<FeeItemsScreen> createState() => _FeeItemsScreenState();
}

class _FeeItemsScreenState extends State<FeeItemsScreen> {
  Court? _selectedCourt;
  late Future<List<Court>> _courtsFuture;
  late Future<List<FeeItem>> _feeItemsFuture;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _valueController = TextEditingController();
  final _defaultValueController = TextEditingController();
  bool _isFixed = false;

  @override
  void initState() {
    super.initState();
    _courtsFuture = DatabaseHelper.instance.readAllCourts();
    _feeItemsFuture = Future.value([]);
  }

  void _refreshFeeItems() {
    if (_selectedCourt != null) {
      setState(() {
        _feeItemsFuture = DatabaseHelper.instance.readFeeItemsByCourt(_selectedCourt!.id!);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _valueController.dispose();
    _defaultValueController.dispose();
    super.dispose();
  }

  Future<void> _showForm(FeeItem? feeItem) async {
    if (feeItem != null) {
      _nameController.text = feeItem.name;
      _isFixed = feeItem.isFixed;
      _valueController.text = feeItem.value != null ? AmountFormatter.formatAmount(feeItem.value) : '';
      _defaultValueController.text = feeItem.defaultValue != null ? AmountFormatter.formatAmount(feeItem.defaultValue) : '';
    } else {
      _nameController.text = '';
      _isFixed = false;
      _valueController.text = '';
      _defaultValueController.text = '';
    }

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(feeItem == null ? 'إضافة بند رسوم' : 'تعديل بند رسوم'),
        content: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: 'اسم البند'),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'الرجاء إدخال اسم البند';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('هل القيمة ثابتة؟'),
                      Checkbox(
                        value: _isFixed,
                        onChanged: (value) {
                          setState(() {
                            _isFixed = value!;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_isFixed)
                    TextFormField(
                      controller: _valueController,
                      decoration: const InputDecoration(labelText: 'القيمة الثابتة'),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (_isFixed && (value == null || value.isEmpty)) {
                          return 'الرجاء إدخال القيمة الثابتة';
                        }
                        if (value != null && value.isNotEmpty) {
                          if (AmountFormatter.parseAmount(value) == null) {
                            return 'الرجاء إدخال قيمة صحيحة';
                          }
                        }
                        return null;
                      },
                    ),
                  if (!_isFixed)
                    TextFormField(
                      controller: _defaultValueController,
                      decoration: const InputDecoration(
                        labelText: 'القيمة الافتراضية (اختيارية)',
                        hintText: 'يمكن تعديلها عند إضافة الإيصال',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          if (AmountFormatter.parseAmount(value) == null) {
                            return 'الرجاء إدخال قيمة صحيحة';
                          }
                        }
                        return null;
                      },
                    ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (_formKey.currentState!.validate()) {
                int itemOrder = 0;
                if (feeItem == null) {
                  // بند جديد - احصل على الترتيب التالي
                  itemOrder = await DatabaseHelper.instance.getNextOrderForCourt(_selectedCourt!.id!) + 1;
                } else {
                  // تعديل بند موجود - احتفظ بالترتيب الحالي
                  itemOrder = feeItem.itemOrder;
                }

                final newItem = FeeItem(
                  id: feeItem?.id,
                  courtId: _selectedCourt!.id!,
                  name: _nameController.text,
                  isFixed: _isFixed,
                  value: _isFixed ? AmountFormatter.parseAmount(_valueController.text) : null,
                  defaultValue: !_isFixed ? AmountFormatter.parseAmount(_defaultValueController.text) : null,
                  itemOrder: itemOrder,
                );

                if (feeItem == null) {
                  await DatabaseHelper.instance.createFeeItem(newItem);
                } else {
                  await DatabaseHelper.instance.updateFeeItem(newItem);
                }
                _refreshFeeItems();
                Navigator.of(context).pop();
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteFeeItem(int id) async {
    await DatabaseHelper.instance.deleteFeeItem(id);
    _refreshFeeItems();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حذف بند الرسوم بنجاح')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(0xFF8B4513), // Brown/Orange from logo
              const Color(0xFF8B4513).withOpacity(0.8),
              Colors.grey.shade50,
            ],
            stops: const [0.0, 0.3, 0.3],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Custom App Bar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Text(
                      'إدارة بنود الرسوم',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: _buildContent(),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _selectedCourt == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showForm(null),
              icon: const Icon(Icons.add),
              label: const Text('إضافة بند'),
              backgroundColor: const Color(0xFF8B4513),
            ),
    );
  }

  Widget _buildContent() {
    return Column(
        children: [
        // Court Selection
        Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
            child: FutureBuilder<List<Court>>(
              future: _courtsFuture,
              builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اختر المحكمة',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF8B4513),
                      fontFamily: 'Cairo',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Court>(
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                  ),
                  value: _selectedCourt,
                  onChanged: (Court? newValue) {
                    setState(() {
                      _selectedCourt = newValue!;
                      _refreshFeeItems();
                    });
                  },
                  items: snapshot.data!.map((Court court) {
                    return DropdownMenuItem<Court>(
                      value: court,
                        child: Text(
                          court.name,
                          style: const TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 16,
                          ),
                        ),
                    );
                  }).toList(),
                  ),
                ],
                );
              },
            ),
          ),
        // Fee Items List
          Expanded(
          child: _selectedCourt == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Icon(
                          Icons.list_alt,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'اختر محكمة لعرض بنود الرسوم',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                )
              : FutureBuilder<List<FeeItem>>(
              future: _feeItemsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8B4513)),
                            ),
                            SizedBox(height: 16),
                            Text(
                              'جاري التحميل...',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      );
                } else if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.red.shade300,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'خطأ: ${snapshot.error}',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.red,
                                fontFamily: 'Cairo',
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Icon(
                                Icons.list_alt,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'لا توجد بنود رسوم لهذه المحكمة',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'اضغط على زر + لإضافة بند جديد',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey,
                                fontFamily: 'Cairo',
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                } else {
                  final feeItems = snapshot.data!;
                  return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: feeItems.length,
                    itemBuilder: (context, index) {
                      final item = feeItems[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            child: Card(
                              elevation: 6,
                              shadowColor: Colors.black.withOpacity(0.1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white,
                                      Colors.grey.shade50,
                                    ],
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // الصف العلوي: الأيقونة والاسم والتفاصيل
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: item.isFixed 
                                                  ? Colors.green.withOpacity(0.1)
                                                  : Colors.orange.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              item.isFixed ? Icons.attach_money : Icons.trending_up,
                                              color: item.isFixed ? Colors.green : Colors.orange,
                                              size: 24,
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                // اسم البند في صف منفصل
                                                Container(
                                                  width: double.infinity,
                                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                                  child: Text(
                                                    item.name,
                                                    style: const TextStyle(
                                                      fontSize: 20,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.black87,
                                                      fontFamily: 'Cairo',
                                                    ),
                                                    textAlign: TextAlign.right,
                                                    maxLines: 2,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                // تفاصيل البند في صف منفصل
                                                Container(
                                                  width: double.infinity,
                                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                                  child: Text(
                                                    item.isFixed 
                                                        ? 'ثابت: ${AmountFormatter.formatAmountWithCurrency(item.value)}'
                                                        : item.defaultValue != null 
                                                            ? 'افتراضي: ${AmountFormatter.formatAmountWithCurrency(item.defaultValue)}'
                                                            : 'متغير',
                                                    style: const TextStyle(
                                                      fontSize: 14,
                                                      color: Colors.grey,
                                                      fontFamily: 'Cairo',
                                                    ),
                                                    textAlign: TextAlign.right,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      // الصف السفلي: أزرار الترتيب والتعديل والحذف
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          // أزرار الترتيب
                                          Row(
                                            children: [
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: IconButton(
                                                  icon: const Icon(Icons.keyboard_arrow_up, color: Colors.purple),
                                                  onPressed: index > 0 ? () => _moveItemUp(index) : null,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: IconButton(
                                                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.purple),
                                                  onPressed: index < feeItems.length - 1 ? () => _moveItemDown(index) : null,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(width: 12),
                                          // أزرار التعديل والحذف
                                          Container(
                                            decoration: BoxDecoration(
                                              color: Colors.blue.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: IconButton(
                                              icon: const Icon(Icons.edit, color: Colors.blue),
                                              onPressed: () => _showForm(item),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            decoration: BoxDecoration(
                                              color: Colors.red.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: IconButton(
                                              icon: const Icon(Icons.delete, color: Colors.red),
                                              onPressed: () => _deleteFeeItem(item.id!),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                          ),
                        ),
                      );
                    },
                  );
                }
              },
            ),
          ),
        ],
    );
  }

  void _moveItemUp(int index) async {
    if (index > 0 && _selectedCourt != null) {
      final feeItems = await DatabaseHelper.instance.readFeeItemsByCourt(_selectedCourt!.id!);
      if (index < feeItems.length) {
        // تبديل الترتيب
        final temp = feeItems[index].itemOrder;
        await DatabaseHelper.instance.updateFeeItemOrder(feeItems[index].id!, feeItems[index - 1].itemOrder);
        await DatabaseHelper.instance.updateFeeItemOrder(feeItems[index - 1].id!, temp);
        
        _refreshFeeItems();
      }
    }
  }

  void _moveItemDown(int index) async {
    if (_selectedCourt != null) {
      final feeItems = await DatabaseHelper.instance.readFeeItemsByCourt(_selectedCourt!.id!);
      if (index < feeItems.length - 1) {
        // تبديل الترتيب
        final temp = feeItems[index].itemOrder;
        await DatabaseHelper.instance.updateFeeItemOrder(feeItems[index].id!, feeItems[index + 1].itemOrder);
        await DatabaseHelper.instance.updateFeeItemOrder(feeItems[index + 1].id!, temp);
        
        _refreshFeeItems();
      }
    }
  }
}
