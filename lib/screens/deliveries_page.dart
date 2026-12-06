
import 'dart:ui' as flutter;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:projectx/screens/add_customer_page.dart';
import 'package:projectx/utils/app_message.dart';

import '../database/database_helper.dart';
import '../models/customer_model.dart';
import '../utils/app_theme.dart';
import 'dart:async';

import 'package:excel/excel.dart' hide Border;
import 'dart:typed_data';
import 'dart:html' as html;

class DeliveriesPage extends StatefulWidget {
  const DeliveriesPage({super.key});

  @override
  State<DeliveriesPage> createState() => _DeliveriesPageState();
}

class _DeliveriesPageState extends State<DeliveriesPage> {
  List<Customer> _customers = [];

  bool _loading = true;

  String _search = '';
  String _filter = 'all';

Timer? _searchDebounce;

static const int _pageSize = 20;

final ScrollController _scrollController =
    ScrollController();

bool _loadingMore = false;
bool _hasMore = true;

bool _exporting = false;

int _offset = 0;
int _requestId = 0;

  @override
void initState() {
  super.initState();

  _scrollController.addListener(_onScroll);

  _loadCustomers(reset: true);
}

@override
void dispose() {
  _searchDebounce?.cancel();
  _scrollController.dispose();
  super.dispose();
}

Future<void> _editCustomer(Customer customer) async {
  final updated = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (context) => AddCustomerPage(
        customer: customer,
      ),
    ),
  );

  if (updated == true && mounted) {
    await _loadCustomers(reset: true);
  }
}

Future<void> _deleteAllCustomers() async {
  if (_customers.isEmpty) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.border),
      ),
      title: const Text(
        'حذف جميع السجلات',
        style: TextStyle(color: AppTheme.error),
      ),
      content: Text(
        'هل أنت متأكد من حذف جميع العملاء؟\n'
        'عدد السجلات الحالية: ${_customers.length}\n'
        'لا يمكن التراجع عن هذه العملية.',
        style: const TextStyle(color: AppTheme.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text(
            'إلغاء',
            style: TextStyle(color: AppTheme.secondaryText),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.error,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('حذف الكل'),
        ),
      ],
    ),
  );

  if (confirmed != true || !mounted) return;

  try {
    setState(() {
      _loading = true;
    });

    await DatabaseHelper.instance.deleteAllCustomers();

    if (!mounted) return;

    setState(() {
      _customers.clear();
      _offset = 0;
      _hasMore = false;
      _loading = false;
      _loadingMore = false;
    });

   AppMessage.success(
  context,
  'تم حذف جميع السجلات بنجاح',
);
  } catch (e) {
    if (!mounted) return;

    setState(() => _loading = false);

   AppMessage.error(
  context,
  'حدث خطأ أثناء حذف جميع السجلات',
);
  }
}


Future<void> _exportExcel() async {
  if (_exporting) {
    debugPrint('Export already running - ignored');
    return;
  }
debugPrint(
  'EXPORT CALL: ${DateTime.now().toIso8601String()} '
  'WIDGET: ${identityHashCode(this)}',
);
  _exporting = true;
  setState(() {});

  debugPrint('EXPORT FUNCTION CALLED');

  try {
    final allCustomers =
        await DatabaseHelper.instance.getAllCustomersForExport();

    if (!mounted) return;

    if (allCustomers.isEmpty) {
      AppMessage.error(
        context,
        'لا توجد بيانات للتصدير',
      );
      return;
    }

    final excel = Excel.createExcel();

    const defaultSheet = 'Sheet1';
    const sheetName = 'العملاء';

    if (excel.tables.containsKey(defaultSheet)) {
      excel.rename(defaultSheet, sheetName);
    }

    final sheet = excel.tables[sheetName]!;

    sheet.appendRow([
      TextCellValue('رقم الشاسيه'),
      TextCellValue('رقم الماتور'),
      TextCellValue('الاسم'),
      TextCellValue('رقم الموبايل'),
      TextCellValue('العنوان'),
      TextCellValue('حالة التسليم'),
      TextCellValue('تاريخ التسجيل'),
      TextCellValue('تاريخ التسليم'),
    ]);

    for (final customer in allCustomers) {
      sheet.appendRow([
        TextCellValue(customer.chassisNumber),
        TextCellValue(customer.engineNumber),
        TextCellValue(customer.name),
        TextCellValue(customer.phone),
        TextCellValue(customer.address),
        TextCellValue(
          customer.isDelivered ? 'تم التسليم' : 'لم يتم التسليم',
        ),
        TextCellValue(_formatDate(customer.createdAt)),
        TextCellValue(_formatDate(customer.deliveryDate)),
      ]);
    }

    final bytes = excel.encode();

    if (bytes == null || bytes.isEmpty) {
      throw Exception('Excel generation failed');
    }

    final blob = html.Blob(
      [Uint8List.fromList(bytes)],
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );

    final url = html.Url.createObjectUrlFromBlob(blob);

    final now = DateTime.now();
final date = DateFormat('yyyy-MM-dd_HH-mm').format(now);

final anchor = html.AnchorElement()
  ..href = url
  ..download = 'Customers_$date.xlsx'
  ..style.display = 'none';

    html.document.body!.append(anchor);

    debugPrint('STARTING SINGLE DOWNLOAD');

    anchor.click();

    anchor.remove();

    Future.delayed(const Duration(seconds: 5), () {
      html.Url.revokeObjectUrl(url);
    });

    if (!mounted) return;

    AppMessage.success(
      context,
      'تم تصدير ${allCustomers.length} سجل بنجاح',
    );

  } catch (e, stackTrace) {
    debugPrint('Excel export error: $e');
    debugPrintStack(stackTrace: stackTrace);

    if (mounted) {
      AppMessage.error(
        context,
        'حدث خطأ أثناء تصدير Excel',
      );
    }
  } finally {
    _exporting = false;

    if (mounted) {
      setState(() {});
    }
  }
}


Future<void> _loadCustomers({
  bool reset = false,
}) async {
  if (!reset && (_loadingMore || !_hasMore)) return;

  final requestId = reset ? ++_requestId : _requestId;

  if (reset) {
    setState(() {
      // التحميل الكامل يظهر فقط أول مرة
      _loading = _customers.isEmpty;
      _loadingMore = false;
      _offset = 0;
      _hasMore = true;

      // لا تمسح البيانات القديمة أثناء البحث
    });
  } else {
    setState(() => _loadingMore = true);
  }

  try {
    final data =
        await DatabaseHelper.instance.getCustomersPaginated(
      limit: _pageSize,
      offset: reset ? 0 : _offset,
      search: _search.trim(),
      filter: _filter,
    );

    if (!mounted || requestId != _requestId) return;

    setState(() {
      if (reset) {
        _customers = data;
      } else {
        _customers.addAll(data);
      }

      _offset = _customers.length;
      _hasMore = data.length == _pageSize;

      _loading = false;
      _loadingMore = false;
    });
  } catch (e) {
    if (!mounted || requestId != _requestId) return;

    setState(() {
      _loading = false;
      _loadingMore = false;
    });

    AppMessage.error(
  context,
  'حدث خطأ أثناء تحميل البيانات',
);
  }
}

void _onScroll() {
  if (!_scrollController.hasClients) return;

  if (_scrollController.position.extentAfter < 300) {
    if (!_loadingMore && _hasMore && !_loading) {
      _loadCustomers();
    }
  }
}


  Future<void> _toggleDelivery(Customer customer) async {
    final newStatus = !customer.isDelivered;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.border),
        ),
        title: Text(
          newStatus ? 'تأكيد التسليم' : 'إلغاء التسليم',
          style: const TextStyle(color: AppTheme.goldBright),
        ),
        content: Text(
          newStatus
              ? 'هل تريد تأكيد تسليم الموتوسيكل إلى ${customer.name}؟'
              : 'هل تريد إلغاء حالة التسليم؟',
          style: const TextStyle(color: AppTheme.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'إلغاء',
              style: TextStyle(color: AppTheme.secondaryText),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await DatabaseHelper.instance.updateDeliveryStatus(
        customer.id!,
        newStatus,
      );

      await _loadCustomers(reset: true);
    } catch (e) {
      if (!mounted) return;

     AppMessage.error(
  context,
  'حدث خطأ أثناء تحديث حالة التسليم',
);
    }
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.border),
        ),
        title: const Text(
          'حذف السجل',
          style: TextStyle(color: AppTheme.goldBright),
        ),
        content: Text(
          'هل تريد حذف بيانات ${customer.name}؟',
          style: const TextStyle(color: AppTheme.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'إلغاء',
              style: TextStyle(color: AppTheme.secondaryText),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'حذف',
              style: TextStyle(color: AppTheme.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
     await DatabaseHelper.instance.deleteCustomer(customer.id!);
await _loadCustomers(reset: true);
    } catch (e) {
      if (!mounted) return;

     AppMessage.error(
  context,
  'حدث خطأ أثناء حذف السجل',
);
    }
  }

  String _formatDate(String? date) {
    if (date == null) return 'غير محدد';

    try {
      final parsed = DateTime.parse(date);
      return DateFormat('dd/MM/yyyy - hh:mm a').format(parsed);
    } catch (_) {
      return 'غير محدد';
    }
  }

  Widget _buildFilter(String value, String label) {
    final selected = _filter == value;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
  setState(() => _filter = value);
  _loadCustomers(reset: true);
},
      backgroundColor: AppTheme.surface,
      selectedColor: AppTheme.button.withValues(alpha: 0.2),
      side: BorderSide(
        color: selected ? AppTheme.goldLight : AppTheme.border,
      ),
      labelStyle: TextStyle(
        color: selected ? AppTheme.goldBright : AppTheme.secondaryText,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      checkmarkColor: AppTheme.goldBright,
    );
  }

  Widget _buildCustomerCard(Customer customer) {
    final delivered = customer.isDelivered;

    final statusColor = delivered
        ? AppTheme.success
        : Colors.orange;

    return Card(
  margin: const EdgeInsets.only(bottom: 14),
  color: AppTheme.surface,
  elevation: 0,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
    side: const BorderSide(color: AppTheme.border),
  ),
  child: InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () => _editCustomer(customer),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppTheme.button.withValues(alpha: 0.15),
                  child: const Icon(
                    Icons.person,
                    color: AppTheme.goldLight,
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Text(
                    customer.name,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.goldBright,
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    delivered ? 'تم التسليم' : 'لم يتم التسليم',
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(
              height: 25,
              color: AppTheme.divider,
            ),

            _infoRow(
              Icons.directions_car_outlined,
              'رقم الشاسيه',
              customer.chassisNumber,
            ),

            _infoRow(
              Icons.settings_outlined,
              'رقم الماتور',
              customer.engineNumber,
            ),

            _infoRow(
              Icons.phone_outlined,
              'الموبايل',
              customer.phone,
            ),

           _infoRow(
  Icons.location_on_outlined,
  'العنوان',
  customer.address,
),

_infoRow(
  Icons.calendar_today_outlined,
  'تاريخ الاستلام',
  _formatDate(customer.createdAt),
),

            if (delivered) ...[
              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.success.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.success.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month,
                      color: AppTheme.successLight,
                    ),

                    const SizedBox(width: 9),

                    Expanded(
                      child: Text(
                        'تاريخ التسليم: ${_formatDate(customer.deliveryDate)}',
                        style: const TextStyle(
                          color: AppTheme.successLight,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _toggleDelivery(customer),
                    icon: Icon(
                      delivered
                          ? Icons.undo_rounded
                          : Icons.check_circle_outline,
                    ),
                    label: Text(
                      delivered ? 'إلغاء التسليم' : 'تأكيد التسليم',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: delivered
                          ? Colors.orange.shade800
                          : AppTheme.success,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),

                const SizedBox(width: 10),

                IconButton(
                  onPressed: () => _deleteCustomer(customer),
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppTheme.error,
                  ),
                  tooltip: 'حذف السجل',
                ),
              ],
            ),
          ],
        ),
      ),
    
     ),
    
    
    
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(
            icon,
            size: 19,
            color: AppTheme.goldLight,
          ),

          const SizedBox(width: 9),

          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.secondaryText,
            ),
          ),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customers = _customers;

    return Directionality(
      textDirection: flutter.TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppTheme.background,

        body: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppTheme.goldLight,
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextField(
                       
onChanged: (value) {
  _search = value;

  _searchDebounce?.cancel();

  _searchDebounce = Timer(
    const Duration(milliseconds: 350),
    () {
      if (!mounted) return;
      _loadCustomers(reset: true);
    },
  );
},

                          style: const TextStyle(
                            color: AppTheme.text,
                          ),
                          decoration: InputDecoration(
                            hintText: 'بحث بالاسم أو الشاسيه أو الماتور...',
                            hintStyle: const TextStyle(
                              color: AppTheme.mutedText,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              color: AppTheme.goldLight,
                            ),
                            filled: true,
                            fillColor: AppTheme.inputBackground,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppTheme.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppTheme.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppTheme.goldLight,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                                             SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilter('all', 'الكل'),
                              const SizedBox(width: 8),
                              _buildFilter('pending', 'لم يتم التسليم'),
                              const SizedBox(width: 8),
                              _buildFilter('delivered', 'تم التسليم'),
                            ],
                          ),
                        ),
                     
                     const SizedBox(height: 14),

SizedBox(
  width: double.infinity,
  height: 46,
  child: OutlinedButton.icon(
    onPressed: _customers.isEmpty
        ? null
        : _deleteAllCustomers,
    icon: const Icon(Icons.delete_forever),
    label: const Text('حذف جميع السجلات'),
    style: OutlinedButton.styleFrom(
      foregroundColor: AppTheme.error,
      side: const BorderSide(color: AppTheme.error),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  ),
),

const SizedBox(height: 10),

SizedBox(
  width: double.infinity,
  height: 46,
  child: ElevatedButton.icon(
    onPressed: _exporting ? null : _exportExcel,
    icon: _exporting
        ? const SizedBox(
            width: 19,
            height: 19,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : const Icon(Icons.file_download_outlined),
    label: Text(
      _exporting ? 'جاري تصدير Excel...' : 'تصدير بيانات Excel',
    ),
    style: ElevatedButton.styleFrom(
      backgroundColor: AppTheme.success,
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  ),
),
                      ],
                    ),
                  ),

                  Expanded(
                    child: customers.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.inbox_outlined,
                                  size: 55,
                                  color: AppTheme.mutedText,
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'لا توجد بيانات مسجلة',
                                  style: TextStyle(
                                    color: AppTheme.secondaryText,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            color: AppTheme.goldLight,
                            backgroundColor: AppTheme.surface,
                         onRefresh: () => _loadCustomers(reset: true),
                           child: ListView.builder(
  controller: _scrollController,
  physics: const BouncingScrollPhysics(
    parent: AlwaysScrollableScrollPhysics(),
  ),
  padding: const EdgeInsets.fromLTRB(
    16,
    4,
    16,
    110,
  ),
  keyboardDismissBehavior:
      ScrollViewKeyboardDismissBehavior.onDrag,
  itemCount: customers.length + (_hasMore ? 1 : 0),
  itemBuilder: (context, index) {
    if (index >= customers.length) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: CircularProgressIndicator(
            color: AppTheme.goldLight,
          ),
        ),
      );
    }

    return _buildCustomerCard(customers[index]);
  },
),
                         
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}