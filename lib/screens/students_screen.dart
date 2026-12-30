import 'dart:typed_data';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'staff_screen.dart';

const List<String> _studentHeaders = [
  'Surname',
  'First name',
  'Middle name',
  'Admission number',
  'NLIN',
  'Class',
  'Age',
  'Gender',
  'Height (cm)',
  'Weight (kg)',
];

const List<String> _howToFill = [
  'How to fill the student sheet',
  '1. Type one student per row, on the Students tab.',
  '2. Surname, First name, Admission number, NLIN and Class are required. Middle name is optional.',
  '3. Class must match a name on the Classes tab exactly.',
  '4. Gender must be Male or Female.',
  '5. Age must be 1 to 30. Height must be 25 to 250 cm. Weight must be 5 to 200 kg.',
  '6. Save the file and upload it. If any row is wrong, nothing is saved.',
];

String _cellText(Data? cell) {
  final value = cell?.value;
  if (value == null) return '';
  return value.toString().trim();
}

String _at(List<String> values, int index) =>
    index < values.length ? values[index] : '';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String? _schoolId;
  List<Map<String, dynamic>> _students = [];
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final membership = await client
          .from('school_members')
          .select('school_id')
          .eq('user_id', userId)
          .limit(1)
          .single();
      final schoolId = membership['school_id'] as String;
      final rows = await client
          .from('students')
          .select(
            'full_name, surname, first_name, middle_name, admission_no, nlin, age, sex, height_cm, weight_kg, classes(name)',
          )
          .eq('school_id', schoolId)
          .order('full_name');
      if (!mounted) return;
      setState(() {
        _schoolId = schoolId;
        _students = List<Map<String, dynamic>>.from(rows);
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load students: $e');
    }
  }

  Future<void> _downloadSheet() async {
    if (_schoolId == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final classes = await Supabase.instance.client
          .from('classes')
          .select('name')
          .eq('school_id', _schoolId!)
          .order('name');
      final excel = Excel.createExcel();
      final studentSheet = excel['Students'];
      studentSheet.appendRow([
        for (final h in _studentHeaders) TextCellValue(h),
      ]);
      final classSheet = excel['Classes'];
      classSheet.appendRow([TextCellValue('Class name')]);
      for (final c in classes) {
        classSheet.appendRow([TextCellValue(c['name'] as String)]);
      }
      final helpSheet = excel['How to fill'];
      for (final line in _howToFill) {
        helpSheet.appendRow([TextCellValue(line)]);
      }
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }
      final bytes = excel.save();
      if (bytes == null) throw 'The sheet could not be made.';
      await FileSaver.instance.saveFile(
        name: 'students_sheet',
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

  bool _headersMatch(List<String> found) {
    if (found.length < _studentHeaders.length) return false;
    for (var i = 0; i < _studentHeaders.length; i++) {
      if (found[i].toLowerCase() != _studentHeaders[i].toLowerCase()) {
        return false;
      }
    }
    return true;
  }

  Future<void> _uploadSheet() async {
    if (_schoolId == null) return;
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
      final sheet = excel.tables['Students'];
      if (sheet == null) {
        throw 'The file has no Students sheet. Use the sheet from the download button.';
      }
      final rows = sheet.rows;
      if (rows.isEmpty) throw 'The Students sheet is empty.';
      final headers = rows.first.map(_cellText).toList();
      if (!_headersMatch(headers)) {
        throw 'The column headings do not match the student sheet. Download a new sheet.';
      }
      final payload = <Map<String, dynamic>>[];
      for (final row in rows.skip(1)) {
        final v = row.map(_cellText).toList();
        if (v.every((x) => x.isEmpty)) continue;
        payload.add({
          'surname': _at(v, 0),
          'first_name': _at(v, 1),
          'middle_name': _at(v, 2),
          'admission_no': _at(v, 3),
          'nlin': _at(v, 4),
          'class_name': _at(v, 5),
          'age': _at(v, 6),
          'sex': _at(v, 7),
          'height_cm': _at(v, 8),
          'weight_kg': _at(v, 9),
        });
      }
      if (payload.isEmpty) throw 'The sheet has no student rows.';
      final saved = await Supabase.instance.client.rpc(
        'apply_student_list',
        params: {'p_school_id': _schoolId, 'p_rows': payload},
      );
      if (mounted) setState(() => _notice = '$saved students saved.');
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = 'Nothing was saved. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => StaffScreen()));
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Brand.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _panelHeader(
    IconData icon,
    Color colour,
    Color background,
    String title,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colour),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Brand.navy,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Brand.navy,
        ),
      ),
    );
  }

  Widget _infoBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, color: Brand.navy),
      ),
    );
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

  Widget _actionCard({
    required IconData icon,
    required Color colour,
    required Color background,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Brand.line),
    );
    return PressScale(
      child: Material(
        color: Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Brand.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _studentCard(Map<String, dynamic> s, int index) {
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Brand.line),
    );
    final nlin = s['nlin'] == null ? 'No NLIN yet' : 'NLIN ${s['nlin']}';
    final className = (s['classes'] as Map?)?['name'] ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressScale(
        child: Material(
          color: Colors.white,
          shape: shape,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.person_rounded, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s['full_name']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${s['admission_no']} · $nlin',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                      Text(
                        '$className · ${s['age']} yrs · ${s['sex']} · ${s['height_cm']} cm · ${s['weight_kg']} kg',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [CsLogo(height: 28), SizedBox(width: 10), Text('Students')],
        ),
        actions: [signOutButton(context)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      Icons.groups_rounded,
                      Brand.green,
                      Brand.softGreen,
                      'Student sheet',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Download the student sheet, fill in every row, then upload it. Every row needs all the required fields.',
                      style: TextStyle(fontSize: 14, color: Brand.muted),
                    ),
                    const SizedBox(height: 16),
                    _actionCard(
                      icon: Icons.file_download_rounded,
                      colour: Brand.blue,
                      background: Brand.softBlue,
                      title: 'Download student sheet',
                      subtitle: 'Get the Excel file',
                      onTap: _busy ? null : _downloadSheet,
                    ),
                    const SizedBox(height: 10),
                    _actionCard(
                      icon: Icons.file_upload_rounded,
                      colour: Brand.green,
                      background: Brand.softGreen,
                      title: 'Upload filled sheet',
                      subtitle: 'Save the students',
                      onTap: _busy ? null : _uploadSheet,
                    ),
                  ],
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_notice != null) _messageBox(_notice!, success: true),
              if (_error != null) _messageBox(_error!, success: false),
              const SizedBox(height: 24),
              _sectionTitle('Students (${_students.length})'),
              if (_students.isEmpty) _infoBox('No students yet.'),
              for (var i = 0; i < _students.length; i++)
                _studentCard(_students[i], i),
              const SizedBox(height: 24),
              PressScale(
                child: OutlinedButton.icon(
                  onPressed: _continue,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
