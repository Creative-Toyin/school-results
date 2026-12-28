import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'nerdc_subjects.dart';

class TemplateSubject {
  final String id;
  final String name;
  final int objective;
  final int theory;
  final int practical;

  const TemplateSubject({
    required this.id,
    required this.name,
    required this.objective,
    required this.theory,
    required this.practical,
  });
}

class TemplateClass {
  final String id;
  final String name;
  final String level;
  final List<TemplateSubject> subjects; // subjects already saved for this class

  const TemplateClass({
    required this.id,
    required this.name,
    required this.level,
    required this.subjects,
  });
}

class ParsedSubject {
  final String subjectId;
  final String classId;
  final String className;
  final String name;
  final int objective;
  final int theory;
  final int practical;

  const ParsedSubject({
    required this.subjectId,
    required this.classId,
    required this.className,
    required this.name,
    required this.objective,
    required this.theory,
    required this.practical,
  });
}

class TemplateReadResult {
  final List<ParsedSubject> rows;
  final List<String> errors;

  const TemplateReadResult({required this.rows, required this.errors});
}

/// All NERDC subjects for a level, with no repeats.
/// Kept for reference. The template no longer uses it.
List<String> suggestedSubjectsForLevel(String level) {
  final keys = level == 'primary' ? ['primary_1_3', 'primary_4_6'] : [level];
  final names = <String>[];
  for (final key in keys) {
    final groups = nerdcSubjectGroups[key];
    if (groups == null) continue;
    for (final list in groups.values) {
      for (final subject in list) {
        if (!names.contains(subject)) names.add(subject);
      }
    }
  }
  return names;
}

/// Builds the .xlsx template: one sheet per class, with only the saved subjects.
Uint8List buildSubjectTemplate(List<TemplateClass> classes) {
  final excel = Excel.createExcel();
  final used = <String>{};

  for (final c in classes) {
    var base = c.name.replaceAll(RegExp(r'[\[\]\*\?/\\:]'), ' ').trim();
    if (base.isEmpty) base = 'Class';
    if (base.length > 31) base = base.substring(0, 31);

    var name = base;
    var n = 2;
    while (used.contains(name.toLowerCase())) {
      final suffix = ' $n';
      final keep = base.length > 31 - suffix.length ? 31 - suffix.length : base.length;
      name = base.substring(0, keep) + suffix;
      n++;
    }
    used.add(name.toLowerCase());

    final sheet = excel[name];
    sheet.appendRow([
      TextCellValue('Subject'),
      TextCellValue('Objective'),
      TextCellValue('Theory'),
      TextCellValue('Practical'),
    ]);
    for (final s in c.subjects) {
      sheet.appendRow([
        TextCellValue(s.name),
        IntCellValue(s.objective),
        IntCellValue(s.theory),
        IntCellValue(s.practical),
      ]);
    }
  }

  // Remove the blank default sheet, unless a class is using that name.
  if (classes.isNotEmpty && !used.contains('sheet1')) {
    excel.delete('Sheet1');
  }

  final bytes = excel.save();
  return Uint8List.fromList(bytes ?? <int>[]);
}

/// Reads an uploaded template. Only saved subjects are accepted, and every
/// saved subject of each class in the file must be present.
TemplateReadResult readSubjectTemplate(Uint8List bytes, List<TemplateClass> classes) {
  final rows = <ParsedSubject>[];
  final errors = <String>[];

  final Excel excel;
  try {
    excel = Excel.decodeBytes(bytes);
  } catch (_) {
    return const TemplateReadResult(
      rows: [],
      errors: ['This file could not be read. Upload the .xlsx template.'],
    );
  }

  final byName = {for (final c in classes) c.name.trim().toLowerCase(): c};

  for (final sheetName in excel.tables.keys) {
    final sheet = excel.tables[sheetName]!;
    final cls = byName[sheetName.trim().toLowerCase()];
    if (cls == null) {
      errors.add('Sheet "$sheetName": no class in this school has this name.');
      continue;
    }

    final savedByName = {for (final s in cls.subjects) s.name.trim().toLowerCase(): s};
    final seen = <String>{};

    for (var i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      final name = _text(row, 0);
      final o = _number(row, 1);
      final t = _number(row, 2);
      final p = _number(row, 3);

      if (name.isEmpty && o == null && t == null && p == null) continue;

      final where = 'Sheet "$sheetName", row ${i + 1}';
      if (name.isEmpty) {
        errors.add('$where: the subject name is missing.');
        continue;
      }

      final key = name.toLowerCase();
      final saved = savedByName[key];
      if (saved == null) {
        errors.add('$where: "$name" is not a saved subject for this class. Add it in the app first.');
        continue;
      }
      if (seen.contains(key)) {
        errors.add('$where: $name appears more than once.');
        continue;
      }
      if (o == null || t == null || p == null || o < 0 || t < 0 || p < 0) {
        errors.add('$where: Objective, Theory and Practical must be whole numbers, 0 or more.');
        continue;
      }
      if (o + t + p != 80) {
        errors.add('$where: $name must add up to 80 (it adds up to ${o + t + p}).');
        continue;
      }

      seen.add(key);
      rows.add(ParsedSubject(
        subjectId: saved.id,
        classId: cls.id,
        className: cls.name,
        name: saved.name,
        objective: o,
        theory: t,
        practical: p,
      ));
    }

    for (final s in cls.subjects) {
      if (!seen.contains(s.name.trim().toLowerCase())) {
        errors.add('Sheet "$sheetName": "${s.name}" is missing. Every saved subject must be in the file.');
      }
    }
  }

  return TemplateReadResult(rows: rows, errors: errors);
}

CellValue? _value(List<Data?> row, int col) {
  return col < row.length ? row[col]?.value : null;
}

String _text(List<Data?> row, int col) {
  final v = _value(row, col);
  if (v == null) return '';
  return '${v.toString() == 'null' ? '' : (v is TextCellValue ? v.value : v)}'.trim();
}

int? _number(List<Data?> row, int col) {
  final v = _value(row, col);
  if (v is IntCellValue) return v.value;
  if (v is DoubleCellValue) {
    final d = v.value;
    return d == d.roundToDouble() ? d.toInt() : null;
  }
  if (v is TextCellValue) return int.tryParse('${v.value}'.trim());
  return null;
}