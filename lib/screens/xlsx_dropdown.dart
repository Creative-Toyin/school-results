import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

// The excel package cannot write dropdowns, so this adds one to a saved .xlsx file.
// The choices come from column A of [listSheet], from row 2 down to [listLastRow].
Uint8List addDropdown({
  required Uint8List xlsx,
  required String sheetName,
  required String column,
  required int firstRow,
  required int lastRow,
  required String listSheet,
  required int listLastRow,
}) {
  final archive = ZipDecoder().decodeBytes(xlsx);

  String readText(String name) {
    final file = archive.findFile(name);
    if (file == null) throw 'The sheet file has an unexpected layout.';
    return utf8.decode(file.content as List<int>);
  }

  final workbook = readText('xl/workbook.xml');
  final rels = readText('xl/_rels/workbook.xml.rels');

  // Find the file that holds the sheet called [sheetName].
  String? sheetRelId;
  for (final m in RegExp(r'<sheet\b[^>]*>').allMatches(workbook)) {
    final tag = m.group(0)!;
    if (RegExp('name="${RegExp.escape(sheetName)}"').hasMatch(tag)) {
      sheetRelId = RegExp(r'r:id="([^"]+)"').firstMatch(tag)?.group(1);
    }
  }
  if (sheetRelId == null) throw 'The Staff sheet could not be found.';

  String? sheetPath;
  for (final m in RegExp(r'<Relationship\b[^>]*>').allMatches(rels)) {
    final tag = m.group(0)!;
    if (RegExp('Id="${RegExp.escape(sheetRelId)}"').hasMatch(tag)) {
      final target = RegExp(r'Target="([^"]+)"').firstMatch(tag)!.group(1)!;
      sheetPath = target.startsWith('/') ? target.substring(1) : 'xl/$target';
    }
  }
  if (sheetPath == null) throw 'The Staff sheet could not be found.';

  var xml = readText(sheetPath);
  if (xml.contains('<dataValidations')) {
    throw 'The sheet already has a dropdown.';
  }

  final range = '$column$firstRow:$column$lastRow';
  final formula = "'$listSheet'!\$A\$2:\$A\$$listLastRow";
  final block = '<dataValidations count="1">'
      '<dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="$range">'
      '<formula1>$formula</formula1>'
      '</dataValidation>'
      '</dataValidations>';

  // The block must sit before these elements, so put it before the first one found.
  const after = [
    '<hyperlinks',
    '<printOptions',
    '<pageMargins',
    '<pageSetup',
    '<headerFooter',
    '<drawing',
    '<legacyDrawing',
    '<tableParts',
    '<extLst',
    '</worksheet>',
  ];
  var at = -1;
  for (final tag in after) {
    final i = xml.indexOf(tag);
    if (i != -1 && (at == -1 || i < at)) at = i;
  }
  if (at == -1) throw 'The sheet file has an unexpected layout.';
  xml = xml.substring(0, at) + block + xml.substring(at);

  final out = Archive();
  for (final file in archive.files) {
    if (!file.isFile) continue;
    final data = file.name == sheetPath
        ? utf8.encode(xml)
        : file.content as List<int>;
    out.addFile(ArchiveFile(file.name, data.length, data));
  }
  final encoded = ZipEncoder().encode(out);
  return Uint8List.fromList(encoded!);
}
