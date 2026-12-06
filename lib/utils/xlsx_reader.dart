import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

List<List<String?>> readFirstWorksheetRows(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final workbookFile = archive.findFile('xl/workbook.xml');
  final relationshipsFile = archive.findFile('xl/_rels/workbook.xml.rels');

  if (workbookFile == null || relationshipsFile == null) {
    throw const FormatException('ملف Excel غير صالح');
  }

  final workbook = XmlDocument.parse(utf8.decode(workbookFile.content));
  final relationships = XmlDocument.parse(
    utf8.decode(relationshipsFile.content),
  );
  final relationTargets = <String, String>{};
  String? sharedStringsPath;

  for (final relation in relationships.findAllElements('Relationship')) {
    final id = relation.getAttribute('Id');
    final target = relation.getAttribute('Target');
    final type = relation.getAttribute('Type');

    if (id == null || target == null || type == null) continue;

    final path = target.startsWith('/')
        ? target.substring(1)
        : target.startsWith('xl/')
        ? target
        : 'xl/$target';

    if (type.endsWith('/worksheet')) {
      relationTargets[id] = path;
    } else if (type.endsWith('/sharedStrings')) {
      sharedStringsPath = path;
    }
  }

  String? worksheetPath;
  for (final sheet in workbook.findAllElements('sheet')) {
    final relationshipId = sheet.getAttribute('r:id');
    final path =
        relationshipId == null ? null : relationTargets[relationshipId];
    if (path != null) {
      worksheetPath = path;
      break;
    }
  }

  if (worksheetPath == null) {
    throw const FormatException('ملف Excel لا يحتوي على أوراق بيانات');
  }

  final worksheetFile = archive.findFile(worksheetPath);
  if (worksheetFile == null) {
    throw const FormatException('تعذر قراءة ورقة البيانات في ملف Excel');
  }

  final sharedStringsFile = sharedStringsPath == null
      ? null
      : archive.findFile(sharedStringsPath);
  final sharedStrings = sharedStringsFile == null
      ? <String>[]
      : XmlDocument.parse(utf8.decode(sharedStringsFile.content))
            .findAllElements('si')
            .map(
              (item) => item
                  .findAllElements('t')
                  .map((text) => text.innerText)
                  .join(),
            )
            .toList();

  final worksheet = XmlDocument.parse(utf8.decode(worksheetFile.content));
  final sheetData = worksheet.findAllElements('sheetData');
  if (sheetData.isEmpty) return [];

  return sheetData.first.findElements('row').map((xmlRow) {
    final row = <String?>[];

    for (final cell in xmlRow.findElements('c')) {
      final reference = cell.getAttribute('r');
      final columnLetters = reference == null
          ? null
          : RegExp(r'^[A-Za-z]+').firstMatch(reference);
      if (columnLetters == null) {
        throw const FormatException('خلية Excel تحتوي على عنوان غير صالح');
      }

      var columnIndex = 0;
      for (final codeUnit in columnLetters.group(0)!.toUpperCase().codeUnits) {
        columnIndex = columnIndex * 26 + codeUnit - 64;
      }
      columnIndex--;

      while (row.length <= columnIndex) {
        row.add(null);
      }

      final type = cell.getAttribute('t');
      final valueElements = cell.findElements('v');
      final rawValue =
          valueElements.isEmpty ? null : valueElements.first.innerText;

      if (type == 's') {
        final stringIndex = rawValue == null ? null : int.tryParse(rawValue);
        if (stringIndex == null ||
            stringIndex < 0 ||
            stringIndex >= sharedStrings.length) {
          throw const FormatException('ملف Excel يحتوي على نص غير صالح');
        }
        row[columnIndex] = sharedStrings[stringIndex];
      } else if (type == 'inlineStr') {
        row[columnIndex] = cell
            .findAllElements('t')
            .map((text) => text.innerText)
            .join();
      } else {
        row[columnIndex] = rawValue;
      }
    }

    return row;
  }).toList();
}
