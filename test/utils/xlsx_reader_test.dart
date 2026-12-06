import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:projectx/utils/xlsx_reader.dart';

void main() {
  test('reads the first worksheet when a chartsheet comes first', () async {
    final bytes = await File('assets/اختبار.xlsx').readAsBytes();

    final rows = readFirstWorksheetRows(bytes);

    expect(rows, isNotEmpty);
    expect(rows.first[0], 'الرقم');
    expect(rows.first[1]?.trim(), 'رقم الشاسية');
    expect(rows.first[2]?.trim(), 'رقم الماتور');
    expect(rows.first[3]?.trim(), 'الاسم');
    expect(rows.first[4]?.trim(), 'الموديل');
    expect(rows.first[5]?.trim(), 'رقم الموبايل');
    expect(rows[1][1], 'LD3PCK4JXK8053553');
    expect(rows[1][2], '18912206');
    expect(rows[1][3], 'ياسر محمود محمد ابراهيم');
    expect(rows[1][5], '1500025341');
  });
}
