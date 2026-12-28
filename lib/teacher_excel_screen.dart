import 'dart:typed_data';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/app_theme.dart';
import 'teacher_score_service.dart';

const List<String> _scoreHelp = [
  'How to fill the score sheet',
  '1. Only type in the score columns. Do not change Class, Subject, Admission number, Full name or the three ID columns at the end.',
  '2. CA 1 and CA 2 are out of 5. CA 3 and CA 4 are out of 5. Exam is out of 80.',
  '3. Leave a score empty if it is not ready. A row with no scores at all is skipped.',
  '4. Save the file and upload it. If any row is wrong, nothing is saved.',
  '5. Only your own subjects appear in this sheet.',
];

String _cellText(Data? cell) {
  final value = cell?.value;
  if (value == null) return '';
  return value.toString().trim();
}

String _at(List<String> values, int index) =>
    index < values.length ? values[index] : '';

CellValue? _numCell(dynamic v) {
  final n = num.tryParse('${v ?? ''}');
  return n == null ? null : DoubleCellValue(n.toDouble());
}

List<String> _headersFor(String report) {
  return [
    'Class',
    'Subject',
    'Admission number',
    'Full name',
    'CA 1',
    'CA 2',
    if (report == 'full') ...['CA 3', 'CA 4', 'Exam'],
    'Student ID',
    'Class ID',
    'Subject ID',
  ];
}

class TeacherExcelScreen extends StatefulWidget {
  const TeacherExcelScreen({super.key});

  @override
  State<TeacherExcelScreen> createState() => _TeacherExcelScreenState();
}

class _TeacherExcelScreenState extends State<TeacherExcelScreen> {
  final _svc = TeacherScoreService();
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _notice;
  String? _term;
  String? _report;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _svc.teacherHome();
      final first = rows.isEmpty ? null : rows.first;
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _term = first?['active_term'] as String?;
        _report = first?['open_report'] as String?;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your subjects: $e';
        _loading = false;
      });
    }
  }

  Future<void> _download() async {
    final term = _term;
    final report = _report;
    if (term == null || report == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Scores'];
      sheet.appendRow([for (final h in _headersFor(report)) TextCellValue(h)]);
      for (final r in _rows) {
        final classId = '${r['class_id']}';
        final subjectId = '${r['subject_id']}';
        final students = await _svc.scoreSheet(
          classId: classId,
          subjectId: subjectId,
          term: term,
        );
        for (final s in students) {
          final cells = <CellValue?>[
            TextCellValue('${r['class_name']}'),
            TextCellValue('${r['subject_name']}'),
            TextCellValue('${s['admission_no'] ?? ''}'),
            TextCellValue('${s['full_name'] ?? ''}'),
            _numCell(s['ca1']),
            _numCell(s['ca2']),
            if (report == 'full') ...[
              _numCell(s['ca3']),
              _numCell(s['ca4']),
              _numCell(s['exam']),
            ],
            TextCellValue('${s['student_id']}'),
            TextCellValue(classId),
            TextCellValue(subjectId),
          ];
          sheet.appendRow(cells);
        }
      }
      final helpSheet = excel['How to fill'];
      for (final line in _scoreHelp) {
        helpSheet.appendRow([TextCellValue(line)]);
      }
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }
      final bytes = excel.save();
      if (bytes == null) throw 'The sheet could not be made.';
      await FileSaver.instance.saveFile(
        name: 'score_sheet_${term}_$report',
        bytes: Uint8List.fromList(bytes),
        fileExtension: 'xlsx',
        mimeType: MimeType.other,
      );
      if (mounted) {
        setState(
          () => _notice = 'Sheet downloaded. Fill it in, then upload it.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not download the sheet: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final term = _term;
    final report = _report;
    if (term == null || report == null) return;
    final file = await FilePicker.pickFile();
    if (file == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final excel = Excel.decodeBytes(bytes);
      final sheet = excel.tables['Scores'];
      if (sheet == null) {
        throw 'The file has no Scores sheet. Use the sheet from the download button.';
      }
      final rows = sheet.rows;
      if (rows.isEmpty) throw 'The Scores sheet is empty.';

      final expected = _headersFor(report);
      final headers = rows.first.map(_cellText).toList();
      for (var i = 0; i < expected.length; i++) {
        if (i >= headers.length ||
            headers[i].toLowerCase() != expected[i].toLowerCase()) {
          throw 'The column headings do not match. Download a new sheet.';
        }
      }

      final scoreCount = report == 'full' ? 5 : 2;
      final idStart = expected.length - 3;
      final payload = <Map<String, dynamic>>[];

      for (var i = 1; i < rows.length; i++) {
        final v = rows[i].map(_cellText).toList();
        final rowNo = i + 1;
        final scoreTexts = [for (var k = 0; k < scoreCount; k++) _at(v, 4 + k)];
        if (scoreTexts.every((t) => t.isEmpty)) continue;

        for (final t in scoreTexts) {
          if (t.isNotEmpty && num.tryParse(t) == null) {
            throw 'Row $rowNo has a score that is not a number. Nothing was saved.';
          }
        }
        final studentId = _at(v, idStart);
        final classId = _at(v, idStart + 1);
        final subjectId = _at(v, idStart + 2);
        if (studentId.isEmpty || classId.isEmpty || subjectId.isEmpty) {
          throw 'Row $rowNo is missing an ID. Download a new sheet. Nothing was saved.';
        }

        num? n(int k) => num.tryParse(_at(v, k));
        payload.add({
          'student_id': studentId,
          'class_id': classId,
          'subject_id': subjectId,
          'ca1': n(4),
          'ca2': n(5),
          if (report == 'full') ...{'ca3': n(6), 'ca4': n(7), 'exam': n(8)},
        });
      }

      if (payload.isEmpty) {
        throw 'No row has any scores, so nothing was saved.';
      }

      final saved = await Supabase.instance.client.rpc(
        'upload_scores',
        params: {'p_term': term, 'p_report': report, 'p_rows': payload},
      );
      if (mounted) {
        setState(() => _notice = '$saved scores saved.');
      }
    } catch (e) {
      final message = e is PostgrestException ? e.message : '$e';
      if (mounted) setState(() => _error = 'Nothing was saved. $message');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _messageBox(String text, {required bool success}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success ? Brand.softGreen : const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          color: success ? Brand.green : Colors.red.shade700,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = _term != null && _report != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Score sheet')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  ready ? 'Term: $_term · Report: $_report' : 'Scores are not open yet. Ask the admin to open the report.',
                  style: const TextStyle(color: Brand.muted),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: ready && !_busy ? _download : null,
                  icon: const Icon(Icons.file_download_rounded),
                  label: const Text('Download my score sheet'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: ready && !_busy ? _upload : null,
                  icon: const Icon(Icons.file_upload_rounded),
                  label: const Text('Upload filled sheet'),
                ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_notice != null) _messageBox(_notice!, success: true),
                if (_error != null) _messageBox(_error!, success: false),
              ],
            ),
    );
  }
}
