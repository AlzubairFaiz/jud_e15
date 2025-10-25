import 'package:flutter/material.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/models/court_model.dart';
import 'package:jud_e15/models/fee_item_model.dart';
import 'package:jud_e15/models/receipt_model.dart';
import 'package:jud_e15/models/receipt_detail_model.dart';
import 'package:jud_e15/models/receipt_with_court_model.dart';
import 'package:jud_e15/utils/amount_formatter.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class EditReceiptScreen extends StatefulWidget {
  final ReceiptWithCourt receiptWithCourt;

  const EditReceiptScreen({
    super.key,
    required this.receiptWithCourt,
  });

  @override
  State<EditReceiptScreen> createState() => _EditReceiptScreenState();
}

class _EditReceiptScreenState extends State<EditReceiptScreen> {
  final _formKey = GlobalKey<FormState>();
  Court? _selectedCourt;
  List<Court> _courts = [];
  List<FeeItem> _feeItems = [];
  final Map<int, TextEditingController> _feeControllers = {};

  final _receiptNumberController = TextEditingController();
  final _receivedFromController = TextEditingController();
  final _notesController = TextEditingController();

  late stt.SpeechToText _speech;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    _courts = await DatabaseHelper.instance.readAllCourts();
    
    // تحميل بيانات الإيصال الحالي
    final receipt = widget.receiptWithCourt.receipt;
    _receiptNumberController.text = AmountFormatter.formatAmount(receipt.receiptNumber.toDouble());
    _receivedFromController.text = receipt.receivedFrom;
    _notesController.text = receipt.notes ?? '';
    
    // تحديد المحكمة المحددة
    _selectedCourt = _courts.firstWhere((c) => c.id == receipt.courtId);
    
    // تحميل بنود الرسوم للمحكمة المحددة
    await _loadFeeItems();
    
    // تحميل المبالغ الحالية للإيصال
    await _loadCurrentAmounts();
    
    if (mounted) setState(() {});
  }

  Future<void> _loadFeeItems() async {
    if (_selectedCourt == null) return;
    _feeItems = await DatabaseHelper.instance.readFeeItemsByCourt(_selectedCourt!.id!);
    _feeControllers.clear();
    for (var item in _feeItems) {
      String initialValue = '';
      // للإيصالات الملغية، نعرض القيم الثابتة والافتراضية الأصلية
      if (widget.receiptWithCourt.receipt.isCancelled) {
        if (item.isFixed) {
          initialValue = AmountFormatter.formatAmount(item.value);
        } else if (item.defaultValue != null) {
          initialValue = AmountFormatter.formatAmount(item.defaultValue);
        }
      } else {
        // للإيصالات العادية، نعرض القيم الافتراضية فقط
        if (item.isFixed) {
          initialValue = AmountFormatter.formatAmount(item.value);
        } else if (item.defaultValue != null) {
          initialValue = AmountFormatter.formatAmount(item.defaultValue);
        }
      }
      _feeControllers[item.id!] = TextEditingController(text: initialValue);
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadCurrentAmounts() async {
    final receiptDetails = await DatabaseHelper.instance.readReceiptDetailsByReceiptId(widget.receiptWithCourt.receipt.id!);
    
    // إذا كان الإيصال ملغياً، نعرض القيم الثابتة والافتراضية الأصلية
    if (widget.receiptWithCourt.receipt.isCancelled) {
      for (var item in _feeItems) {
        if (_feeControllers.containsKey(item.id)) {
          String initialValue = '';
          if (item.isFixed) {
            initialValue = AmountFormatter.formatAmount(item.value);
          } else if (item.defaultValue != null) {
            initialValue = AmountFormatter.formatAmount(item.defaultValue);
          }
          _feeControllers[item.id!]!.text = initialValue;
        }
      }
    } else {
      // للإيصالات العادية، نعرض المبالغ المحفوظة
      for (var detail in receiptDetails) {
        // البحث عن بند الرسوم بالاسم
        final feeItem = _feeItems.firstWhere(
          (item) => item.name == detail.feeItemName,
          orElse: () => FeeItem(
            id: -1,
            courtId: 0,
            name: detail.feeItemName,
            isFixed: false,
          ),
        );
        
        if (feeItem.id != -1 && _feeControllers.containsKey(feeItem.id)) {
          _feeControllers[feeItem.id!]!.text = AmountFormatter.formatAmount(detail.amount);
        }
      }
    }
    
    if (mounted) setState(() {});
  }

  Future<void> _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) => print('onStatus: $val'),
        onError: (val) => print('onError: $val'),
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setState(() {
            _receivedFromController.text = val.recognizedWords;
          }),
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  @override
  void dispose() {
    _receiptNumberController.dispose();
    _receivedFromController.dispose();
    _notesController.dispose();
    _feeControllers.values.forEach((controller) => controller.dispose());
    super.dispose();
  }

  Future<void> _saveReceipt() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final receipt = Receipt(
        id: widget.receiptWithCourt.receipt.id,
        receiptNumber: int.parse(_receiptNumberController.text),
        courtId: _selectedCourt!.id!,
        receivedFrom: _receivedFromController.text,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
        createdAt: widget.receiptWithCourt.receipt.createdAt,
        isCancelled: false, // إعادة تعيين حالة الإلغاء
      );

      await DatabaseHelper.instance.updateReceipt(receipt);

      // حذف التفاصيل القديمة
      await DatabaseHelper.instance.deleteReceiptDetailsByReceiptId(receipt.id!);

      // إضافة التفاصيل الجديدة
      for (var entry in _feeControllers.entries) {
        final feeItemId = entry.key;
        final amount = AmountFormatter.parseAmount(entry.value.text) ?? 0;
        
        if (amount > 0) {
          final feeItem = _feeItems.firstWhere((item) => item.id == feeItemId);
          final detail = ReceiptDetail(
            receiptId: receipt.id!,
            feeItemName: feeItem.name,
            amount: amount,
          );
          await DatabaseHelper.instance.createReceiptDetail(detail);
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم تحديث الإيصال بنجاح'),
            backgroundColor: Color(0xFF8B4513),
          ),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطأ في تحديث الإيصال: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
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
                      'تعديل الإيصال',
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
                  child: _buildForm(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    double total = 0;
    _feeControllers.forEach((_, controller) {
      total += AmountFormatter.parseAmount(controller.text) ?? 0;
    });

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          TextFormField(
            controller: _receiptNumberController,
            decoration: const InputDecoration(labelText: 'رقم الإيصال'),
            keyboardType: TextInputType.number,
            validator: (value) {
              if (value == null || value.isEmpty) return 'الرجاء إدخال رقم الإيصال';
              if (int.tryParse(value) == null) return 'الرجاء إدخال رقم صحيح';
              return null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<Court>(
            decoration: const InputDecoration(labelText: 'المحكمة'),
            value: _selectedCourt,
            items: _courts.map((court) => DropdownMenuItem(value: court, child: Text(court.name))).toList(),
            onChanged: (court) {
              setState(() {
                _selectedCourt = court;
                _loadFeeItems();
              });
            },
            validator: (value) {
              if (value == null) return 'الرجاء اختيار المحكمة';
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _receivedFromController,
            decoration: InputDecoration(
              labelText: 'وصل من',
              suffixIcon: IconButton(
                icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: _isListening ? Colors.red : null),
                onPressed: _listen,
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return 'الرجاء إدخال اسم المستلم';
              return null;
            },
          ),
          const SizedBox(height: 16),
          if (_feeItems.isNotEmpty) ...[
            const Text(
              'بنود الرسوم',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
            const SizedBox(height: 8),
            ..._feeItems.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextFormField(
                  controller: _feeControllers[item.id!],
                  decoration: InputDecoration(
                    labelText: item.name,
                    hintText: item.isFixed ? 'قيمة ثابتة' : 'قيمة متغيرة',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (value) {
                    setState(() {}); // تحديث المجموع
                  },
                  validator: (value) {
                    if (value != null && value.isNotEmpty) {
                      if (AmountFormatter.parseAmount(value) == null) {
                        return 'الرجاء إدخال قيمة صحيحة';
                      }
                    }
                    return null;
                  },
                ),
              );
            }).toList(),
            const SizedBox(height: 16),
            Text('الإجمالي: ${AmountFormatter.formatAmountWithCurrency(total)}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _notesController,
            decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
            maxLines: 3,
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _saveReceipt,
            child: const Text('حفظ التعديلات'),
          )
        ],
      ),
    );
  }
}
