import 'package:flutter/material.dart';
import 'package:jud_e15/database_helper.dart';
import 'package:jud_e15/models/court_model.dart';
import 'package:jud_e15/models/fee_item_model.dart';
import 'package:jud_e15/models/receipt_model.dart';
import 'package:jud_e15/models/receipt_detail_model.dart';
import 'package:jud_e15/utils/amount_formatter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class AddReceiptScreen extends StatefulWidget {
  const AddReceiptScreen({super.key});

  @override
  State<AddReceiptScreen> createState() => _AddReceiptScreenState();
}

class _AddReceiptScreenState extends State<AddReceiptScreen> {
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
    final lastReceiptNum = await DatabaseHelper.instance.getLastReceiptNumber();
    _courts = await DatabaseHelper.instance.readAllCourts();
    final prefs = await SharedPreferences.getInstance();
    final lastCourtId = prefs.getInt('last_court_id');

    if (mounted) {
      setState(() {
        _receiptNumberController.text = AmountFormatter.formatAmount((lastReceiptNum + 1).toDouble());
        if (lastCourtId != null && _courts.any((c) => c.id == lastCourtId)) {
          _selectedCourt = _courts.firstWhere((c) => c.id == lastCourtId);
          _loadFeeItems();
        }
      });
    }
  }

  Future<void> _loadFeeItems() async {
    if (_selectedCourt == null) return;
    _feeItems = await DatabaseHelper.instance.readFeeItemsByCourt(_selectedCourt!.id!);
    _feeControllers.clear();
    for (var item in _feeItems) {
      String initialValue = '';
      if (item.isFixed) {
        initialValue = AmountFormatter.formatAmount(item.value);
      } else if (item.defaultValue != null) {
        initialValue = AmountFormatter.formatAmount(item.defaultValue);
      }
      _feeControllers[item.id!] = TextEditingController(text: initialValue);
    }
    if (mounted) setState(() {});
  }

  Future<void> _saveLastCourt(int courtId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_court_id', courtId);
  }

  @override
  void dispose() {
    _receiptNumberController.dispose();
    _receivedFromController.dispose();
    _notesController.dispose();
    _feeControllers.forEach((_, controller) => controller.dispose());
    super.dispose();
  }

  void _clearForm() {
    _receiptNumberController.clear();
    _receivedFromController.clear();
    _notesController.clear();
    // إعادة تحميل بنود الرسوم مع القيم الافتراضية
    _loadFeeItems();
    setState(() {});
  }

  void _saveReceipt() async {
    if (_formKey.currentState!.validate()) {
      try {
        final receipt = Receipt(
          receiptNumber: int.parse(_receiptNumberController.text),
          courtId: _selectedCourt!.id!,
          receivedFrom: _receivedFromController.text,
          notes: _notesController.text,
          createdAt: DateTime.now(),
        );

        final List<ReceiptDetail> details = [];
        _feeControllers.forEach((itemId, controller) {
          final amount = AmountFormatter.parseAmount(controller.text);
          if (amount != null && amount > 0) {
            final item = _feeItems.firstWhere((i) => i.id == itemId);
            details.add(ReceiptDetail(
              receiptId: 0,
              feeItemName: item.name,
              amount: amount,
            ));
          }
        });

        if (details.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('لا يمكن حفظ إيصال فارغ. الرجاء إدخال مبلغ واحد على الأقل.')),
          );
          return;
        }

        await DatabaseHelper.instance.createReceipt(receipt, details);

        // إظهار رسالة النجاح في الوسط
        showDialog(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: Colors.green,
                    size: 60,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'تم حفظ الإيصال بنجاح!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      color: Color(0xFF8B4513),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text(
                    'موافق',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                      color: Color(0xFF8B4513),
                    ),
                  ),
                ),
              ],
            );
          },
        );
        
        // مسح النموذج للاستعداد لإيصال جديد
        _clearForm();
        
        // تحديث رقم الإيصال التالي
        await _loadInitialData();

      } on DatabaseException catch (e) {
        String errorMessage = 'حدث خطأ في قاعدة البيانات.';
        if (e.isUniqueConstraintError()) {
          errorMessage = 'رقم الإيصال المدخل موجود بالفعل. الرجاء إدخال رقم جديد.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage)),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ غير متوقع: ${e.toString()}')),
        );
      }
    }
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {},
        onError: (val) {},
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          localeId: 'ar_SA',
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
                    const Expanded(
                      child: Text(
                        'إضافة إيصال جديد',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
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
                  if (court != null) _saveLastCourt(court.id!);
                });
              },
              validator: (value) => value == null ? 'الرجاء اختيار محكمة' : null,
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
              validator: (value) => value!.isEmpty ? 'الرجاء إدخال اسم الدافع' : null,
            ),
            const SizedBox(height: 16),
            if (_selectedCourt != null) ...[
              const Text('بنود الرسوم:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Divider(),
              ..._feeItems.map((item) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: TextFormField(
                    controller: _feeControllers[item.id!],
                    decoration: InputDecoration(labelText: item.name),
                    keyboardType: TextInputType.number,
                    readOnly: item.isFixed,
                    onChanged: (_) => setState(() {}),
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
              child: const Text('حفظ الإيصال'),
            )
          ],
        ),
      );
  }
}
