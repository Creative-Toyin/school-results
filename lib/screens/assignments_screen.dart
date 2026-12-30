import 'dart:typed_data';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'grade_bands_screen.dart';

const List<String> _assignmentHeaders = [
  'Teacher ID',
  'Teacher name',
  'Class',
  'Subject',
  'Class teacher',
];

const List<String> _assignmentHelp = [
  'How to fill the assignment sheet',
  '1. The Class and Subject columns are already filled in. Do not change them.',
  '2. In Teacher ID, type the teacher ID from the Staff tab, for example T001.',
  '3. Teacher name is for reading only. You can leave it as it is.',
  '4. In Class teacher, type yes for the one teacher who looks after the class. Otherwise leave it empty.',
  '5. Leave Teacher ID empty for any subject nobody teaches yet. Those rows are skipped.',
  '6. Save the file and upload it. If any row is wrong, nothing is saved.',
  'Note: uploading replaces all current assignments.',
];

String _cellText(Data? cell) {
  final value = cell?.value;
  if (value == null) return '';
  return value.toString().trim();
}

String _at(List<String> values, int index) =>
    index < values.length ? values[index] : '';

class AssignmentsScreen extends StatefulWidget {
  const AssignmentsScreen({super.key});

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  String? _schoolId;
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _assignments = [];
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
      final classes = List<Map<String, dynamic>>.from(
        await client
            .from('classes')
            .select('id, name, class_teacher_id')
            .eq('school_id', schoolId)
            .order('name'),
      );
      final subjects = List<Map<String, dynamic>>.from(
        await client
            .from('subjects')
            .select('id, name, class_id')
            .eq('school_id', schoolId)
            .order('name'),
      );
      final staff = List<Map<String, dynamic>>.from(
        await client
            .from('school_members')
            .select('user_id, staff_id, full_name')
            .eq('school_id', schoolId)
            .not('staff_id', 'is', null)
            .order('staff_id'),
      );
      final assignments = List<Map<String, dynamic>>.from(
        await client
            .from('subject_assignments')
            .select('class_id, subject_id, teacher_id')
            .eq('school_id', schoolId),
      );
      if (!mounted) return;
      setState(() {
        _schoolId = schoolId;
        _classes = classes;
        _subjects = subjects;
        _staff = staff;
        _assignments = assignments;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load assignments: $e');
    }
  }

  Map<String, dynamic>? _staffFor(String? userId) {
    for (final s in _staff) {
      if (s['user_id'] == userId) return s;
    }
    return null;
  }

  Map<String, dynamic>? _assignmentFor(Object? classId, Object? subjectId) {
    for (final a in _assignments) {
      if (a['class_id'] == classId && a['subject_id'] == subjectId) return a;
    }
    return null;
  }

  String _teacherText(String? userId) {
    final s = _staffFor(userId);
    if (s == null) return 'Not assigned';
    return '${s['full_name']} (${s['staff_id']})';
  }

  Future<void> _downloadSheet() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Assignments'];
      sheet.appendRow([for (final h in _assignmentHeaders) TextCellValue(h)]);
      for (final c in _classes) {
        for (final s in _subjects.where((x) => x['class_id'] == c['id'])) {
          final a = _assignmentFor(c['id'], s['id']);
          final teacher = a == null
              ? null
              : _staffFor(a['teacher_id'] as String?);
          final isClassTeacher =
              a != null &&
              c['class_teacher_id'] != null &&
              c['class_teacher_id'] == a['teacher_id'];
          sheet.appendRow([
            TextCellValue(teacher == null ? '' : '${teacher['staff_id']}'),
            TextCellValue(teacher == null ? '' : '${teacher['full_name']}'),
            TextCellValue(c['name'] as String),
            TextCellValue(s['name'] as String),
            TextCellValue(isClassTeacher ? 'yes' : ''),
          ]);
        }
      }
      final staffSheet = excel['Staff'];
      staffSheet.appendRow([
        TextCellValue('Teacher ID'),
        TextCellValue('Teacher name'),
      ]);
      for (final s in _staff) {
        staffSheet.appendRow([
          TextCellValue('${s['staff_id']}'),
          TextCellValue('${s['full_name']}'),
        ]);
      }
      final helpSheet = excel['How to fill'];
      for (final line in _assignmentHelp) {
        helpSheet.appendRow([TextCellValue(line)]);
      }
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }
      final bytes = excel.save();
      if (bytes == null) throw 'The sheet could not be made.';
      await FileSaver.instance.saveFile(
        name: 'assignments_sheet',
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
    if (found.length < _assignmentHeaders.length) return false;
    for (var i = 0; i < _assignmentHeaders.length; i++) {
      if (found[i].toLowerCase() != _assignmentHeaders[i].toLowerCase()) {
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
      final sheet = excel.tables['Assignments'];
      if (sheet == null) {
        throw 'The file has no Assignments sheet. Use the sheet from the download button.';
      }
      final rows = sheet.rows;
      if (rows.isEmpty) throw 'The Assignments sheet is empty.';
      final headers = rows.first.map(_cellText).toList();
      if (!_headersMatch(headers)) {
        throw 'The column headings do not match the assignment sheet. Download a new sheet.';
      }
      final payload = <Map<String, dynamic>>[];
      for (final row in rows.skip(1)) {
        final v = row.map(_cellText).toList();
        final teacherId = _at(v, 0);
        if (teacherId.isEmpty) continue;
        payload.add({
          'teacher_id': teacherId,
          'class_name': _at(v, 2),
          'subject_name': _at(v, 3),
          'class_teacher': _at(v, 4),
        });
      }
      if (payload.isEmpty) {
        throw 'No row has a Teacher ID, so nothing was saved. Type a Teacher ID for at least one subject.';
      }
      final saved = await Supabase.instance.client.rpc(
        'apply_assignment_list',
        params: {'p_school_id': _schoolId, 'p_rows': payload},
      );
      if (mounted) setState(() => _notice = '$saved assignments saved.');
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = 'Nothing was saved. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GradeBandsScreen()),
    );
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

  Widget _subjectCard(
    Map<String, dynamic> s,
    Map<String, dynamic>? a,
    int index,
  ) {
    final assigned = a != null;
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Brand.line),
    );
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
                  child: Icon(Icons.menu_book_rounded, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s['name'] as String,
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
                        a == null
                            ? 'Not assigned'
                            : _teacherText(a['teacher_id'] as String?),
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
                const SizedBox(width: 8),
                Icon(
                  assigned
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: assigned ? Brand.green : Brand.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _listItems() {
    final items = <Widget>[];
    var index = 0;
    for (final c in _classes) {
      final classTeacherId = c['class_teacher_id'] as String?;
      items.add(
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 10),
          child: Text(
            '${c['name']} · Class teacher: ${classTeacherId == null ? 'not set' : _teacherText(classTeacherId)}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Brand.navy,
            ),
          ),
        ),
      );
      for (final s in _subjects.where((x) => x['class_id'] == c['id'])) {
        final a = _assignmentFor(c['id'], s['id']);
        items.add(_subjectCard(s, a, index));
        index++;
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            CsLogo(height: 28),
            SizedBox(width: 10),
            Text('Assignments'),
          ],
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
                      Icons.assignment_ind_rounded,
                      Brand.blue,
                      Brand.softBlue,
                      'Assignment sheet',
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Download the assignment sheet, type a Teacher ID for each subject, then upload it.',
                      style: TextStyle(fontSize: 14, color: Brand.muted),
                    ),
                    const SizedBox(height: 16),
                    _actionCard(
                      icon: Icons.file_download_rounded,
                      colour: Brand.blue,
                      background: Brand.softBlue,
                      title: 'Download sheet',
                      subtitle: 'Get the Excel file',
                      onTap: _busy ? null : _downloadSheet,
                    ),
                    const SizedBox(height: 10),
                    _actionCard(
                      icon: Icons.file_upload_rounded,
                      colour: Brand.green,
                      background: Brand.softGreen,
                      title: 'Upload filled sheet',
                      subtitle: 'Save the teacher IDs',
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
              _sectionTitle('Classes and subjects'),
              if (_classes.isEmpty) _infoBox('No classes yet.'),
              ..._listItems(),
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
