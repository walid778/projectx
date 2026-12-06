import 'dart:ui' as flutter;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:projectx/utils/app_message.dart';

import '../database/database_helper.dart';
import '../models/customer_model.dart';
import '../utils/app_theme.dart';
import '../utils/xlsx_reader.dart';

class AddCustomerPage extends StatefulWidget {
  final Customer? customer;
  final VoidCallback? onCustomerChanged;

  const AddCustomerPage({
  super.key,
  this.customer,
  this.onCustomerChanged,
});

  @override
  State<AddCustomerPage> createState() => _AddCustomerPageState();
}

class _AddCustomerPageState extends State<AddCustomerPage> {
  final _formKey = GlobalKey<FormState>();

  final _chassisController = TextEditingController();
  final _engineController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  bool _loading = false;

  String? _customerFieldForHeader(String header) {
    final normalized = header.toLowerCase().trim().replaceAll(
      RegExp(r'[\s_\-]+'),
      '',
    );

    return switch (normalized) {
      'رقمالشاسيه' ||
      'رقمالشاسية' ||
      'رقمالهيكل' ||
      'chassisnumber' ||
      'chassis' ||
      'vin' => 'chassis',
      'رقمالماتور' || 'رقمالمحرك' || 'enginenumber' || 'engine' => 'engine',
      'الاسم' || 'اسمالعميل' || 'name' || 'customername' => 'name',
      'رقمالموبايل' ||
      'رقمالهاتف' ||
      'رقمالتليفون' ||
      'phonenumber' ||
      'mobile' ||
      'phone' => 'phone',
      'العنوان' ||
      'محافظة' ||
      'المحافظة' ||
      'address' ||
      'governorate' ||
      'city' => 'address',
      _ => null,
    };
  }

@override
void initState() {
  super.initState();

  final customer = widget.customer;

  if (customer != null) {
    _chassisController.text = customer.chassisNumber;
    _engineController.text = customer.engineNumber;
    _nameController.text = customer.name;
    _phoneController.text = customer.phone;
    _addressController.text = customer.address;
  }
}

bool get _isEditing => widget.customer != null;

  @override
  void dispose() {
    _chassisController.dispose();
    _engineController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

Future<void> _saveCustomer() async {
  if (!_formKey.currentState!.validate()) return;

  setState(() => _loading = true);

  try {
    if (_isEditing) {
      final oldCustomer = widget.customer!;

      final updatedCustomer = Customer(
        id: oldCustomer.id,
        chassisNumber: _chassisController.text.trim(),
        engineNumber: _engineController.text.trim(),
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        createdAt: oldCustomer.createdAt,
        isDelivered: oldCustomer.isDelivered,
        deliveryDate: oldCustomer.deliveryDate,
      );

      await DatabaseHelper.instance.updateCustomer(
        updatedCustomer,
      );
    } else {
      final customer = Customer(
        chassisNumber: _chassisController.text.trim(),
        engineNumber: _engineController.text.trim(),
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        createdAt: DateTime.now().toIso8601String(),
      );

      await DatabaseHelper.instance.insertCustomer(customer);
    }

    if (!mounted) return;

widget.onCustomerChanged?.call();

    AppMessage.success(
  context,
  _isEditing
      ? 'تم تحديث بيانات العميل بنجاح'
      : 'تم تسجيل البيانات بنجاح',
);


    if (_isEditing) {
      Navigator.pop(context, true);
    } else {
      _formKey.currentState!.reset();

      _chassisController.clear();
      _engineController.clear();
      _nameController.clear();
      _phoneController.clear();
      _addressController.clear();
    }
  } catch (e) {
    if (!mounted) return;

    final message = e.toString().contains('UNIQUE constraint')
        ? 'رقم الشاسيه مسجل بالفعل'
        : 'حدث خطأ أثناء حفظ البيانات';

   AppMessage.error(context, message);
  } finally {
    if (mounted) {
      setState(() => _loading = false);
    }
  }
}

  Future<void> _importExcel() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
        allowMultiple: false,
      );

      if (result == null) return;

      final bytes = result.files.single.bytes;

      if (bytes == null || bytes.isEmpty) {
        throw Exception('الملف فارغ أو لم تتم قراءته');
      }

      if (!mounted) return;
      setState(() => _loading = true);

      final rows = readFirstWorksheetRows(bytes);
      Map<String, int>? columnIndices;
      var dataStartIndex = 0;

      for (
        var headerIndex = 0;
        headerIndex < rows.length && headerIndex < 10;
        headerIndex++
      ) {
        final headers = <String, int>{};
        for (
          var columnIndex = 0;
          columnIndex < rows[headerIndex].length;
          columnIndex++
        ) {
          final header = rows[headerIndex][columnIndex]?.trim();
          if (header == null || header.isEmpty) continue;

          final field = _customerFieldForHeader(header);
          if (field != null) headers.putIfAbsent(field, () => columnIndex);
        }

        if (['chassis', 'engine', 'name', 'phone'].every(headers.containsKey)) {
          columnIndices = headers;
          dataStartIndex = headerIndex + 1;
          break;
        }
      }

      if (columnIndices == null) {
        throw const FormatException(
          'تعذر تحديد أعمدة رقم الشاسيه والماتور والاسم ورقم الموبايل',
        );
      }

      if (rows.length <= dataStartIndex) {
        throw const FormatException('لا توجد بيانات للاستيراد');
      }

      final customers = <Customer>[];

      for (var i = dataStartIndex; i < rows.length; i++) {
        final row = rows[i];

        String getValue(String field) {
          final index = columnIndices![field];
          if (index == null) return '';
          if (index >= row.length) return '';
          return row[index]?.trim() ?? '';
        }

        final chassis = getValue('chassis');
        final engine = getValue('engine');
        final name = getValue('name');
        final phone = getValue('phone');
        final address = getValue('address');

        // العنوان اختياري
        if (chassis.isEmpty ||
            engine.isEmpty ||
            name.isEmpty ||
            phone.isEmpty) {
          continue;
        }

        customers.add(
          Customer(
            chassisNumber: chassis,
            engineNumber: engine,
            name: name,
            phone: phone,
            address: address,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
      }

      if (customers.isEmpty) {
        throw Exception('لا توجد بيانات صالحة للاستيراد');
      }

      final importResult = await DatabaseHelper.instance.importCustomers(
        customers,
      );

      if (!mounted) return;

      final imported = importResult['imported'] ?? 0;
      final skipped = importResult['skipped'] ?? 0;

      AppMessage.success(
  context,
  'تم استيراد $imported سجل بنجاح وتخطي $skipped سجل مكرر',
);

if (imported > 0) {
  widget.onCustomerChanged?.call();
}

    } catch (e, stackTrace) {
      debugPrint('Excel import error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

     AppMessage.error(
  context,
  'حدث خطأ أثناء الاستيراد: $e',
);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Widget _buildField({
    required String label,
    required IconData icon,
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textDirection: flutter.TextDirection.rtl,
        style: const TextStyle(color: AppTheme.text, fontSize: 15),
        cursorColor: AppTheme.goldLight,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppTheme.goldLight),
          labelStyle: const TextStyle(color: AppTheme.secondaryText),
          filled: true,
          fillColor: AppTheme.inputBackground,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppTheme.borderHover,
              width: 1.5,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.error),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppTheme.error, width: 1.5),
          ),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'هذا الحقل مطلوب';
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: flutter.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppTheme.background,

        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Card(
                color: AppTheme.surface,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppTheme.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.app_registration_rounded,
                          size: 45,
                          color: AppTheme.goldLight,
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'تسجيل البيانات',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppTheme.goldBright,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 25),

                        _buildField(
                          label: 'رقم الشاسيه',
                          icon: Icons.directions_car_outlined,
                          controller: _chassisController,
                        ),

                        _buildField(
                          label: 'رقم الماتور',
                          icon: Icons.settings_outlined,
                          controller: _engineController,
                        ),

                        _buildField(
                          label: 'الاسم',
                          icon: Icons.person_outline,
                          controller: _nameController,
                        ),

                        _buildField(
                          label: 'رقم الموبايل',
                          icon: Icons.phone_outlined,
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                        ),

                        _buildField(
                          label: 'العنوان',
                          icon: Icons.location_on_outlined,
                          controller: _addressController,
                          maxLines: 2,
                        ),

                        const SizedBox(height: 10),

                        SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: _loading ? null : _saveCustomer,
                            icon: _loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTheme.background,
                                    ),
                                  )
                                : const Icon(Icons.save_rounded),
                            label: Text(
                              _loading ? 'جاري الحفظ...' : 'حفظ البيانات',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: _loading ? null : _importExcel,
                            icon: const Icon(Icons.file_upload_outlined),
                            label: const Text('استيراد من Excel'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.goldLight,
                              side: const BorderSide(
                                color: AppTheme.borderHover,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
