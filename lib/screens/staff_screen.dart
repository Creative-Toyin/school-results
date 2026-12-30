import 'dart:math';
import 'dart:typed_data';

import 'package:excel/excel.dart' hide Border;
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'assignments_screen.dart';
import 'setup_read_first.dart';
import 'xlsx_dropdown.dart';

const Map<String, String> _roleNames = {
  'principal': 'Principal',
  'vice_principal': 'Vice principal',
  'class_teacher': 'Class teacher',
  'subject_teacher': 'Subject teacher',
};

const List<String> _staffSheetHeaders = ['Staff ID', 'Full name', 'Role'];

const List<String> _staffSheetHelp = [
  'How to fill the Staff sheet',
  '1. Type one teacher on each row: Staff ID, Full name and Role.',
  '2. Staff ID: leave it blank. The system fills it in, for example SSST01. Type an ID only if you want to choose it for a new teacher.',
  '3. Role: pick one of the words listed on the Roles sheet.',
  '4. Do not change the heading row.',
  '5. Upload is all or nothing. If one row is wrong, no teacher is added.',
];

String _cellText(Data? cell) {
  final value = cell?.value;
  if (value == null) return '';
  return value.toString().trim();
}

String _at(List<String> values, int index) =>
    index < values.length ? values[index] : '';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  final _staffId = TextEditingController();
  final _fullName = TextEditingController();
  String _role = 'subject_teacher';
  List<Map<String, dynamic>> _staff = [];
  Map<String, dynamic>? _school;
  bool _busy = false;
  String? _error;
  String? _notice;
  bool _readAgreed = false;

  @override
  void initState() {
    super.initState();
    _loadSchool();
    _loadStaff();
  }

  @override
  void dispose() {
    _staffId.dispose();
    _fullName.dispose();
    super.dispose();
  }

  Future<void> _loadSchool() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final membership = await client
          .from('school_members')
          .select('school_id')
          .eq('user_id', userId)
          .limit(1)
          .single();
      final school = await client
          .from('schools')
          .select('id, name, code, logo_path, primary_color, secondary_color, allow_multiple_roles')
          .eq('id', membership['school_id'] as String)
          .single();
      if (mounted) setState(() => _school = school);
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not load the school details: $e');
      }
    }
  }

  Future<void> _loadStaff() async {
    try {
      final rows = await Supabase.instance.client
          .from('school_members')
          .select('staff_id, full_name, role')
          .not('staff_id', 'is', null)
          .order('full_name');
      if (!mounted) return;
      final byId = <String, Map<String, dynamic>>{};
      for (final r in rows) {
        final id = '${r['staff_id']}';
        final person = byId.putIfAbsent(
          id,
          () => {
            'staff_id': id,
            'full_name': r['full_name'],
            'roles': <String>[],
          },
        );
        (person['roles'] as List<String>).add('${r['role']}');
      }
      final people = byId.values.toList()
        ..sort((a, b) => '${a['full_name']}'.compareTo('${b['full_name']}'));
      setState(() => _staff = people);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load staff: $e');
    }
  }

  // Gets a readable message from the server's answer.
  String _errorText(Object e, String fallback) {
    try {
      final details = (e as dynamic).details;
      if (details is Map && details['error'] != null) {
        return '${details['error']}';
      }
      if (details != null) return '$details';
    } catch (_) {}
    return '$fallback $e';
  }

  // A login code without easy-to-mix-up letters and numbers.
  String _newCode() {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rng = Random.secure();
    return List.generate(8, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  PdfColor _pdfColor(String? hex, PdfColor fallback) {
    if (hex == null) return fallback;
    try {
      return PdfColor.fromHex(hex);
    } catch (_) {
      return fallback;
    }
  }

  Future<Uint8List?> _logoBytes(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await Supabase.instance.client.storage
          .from('school-logos')
          .download(path);
    } catch (_) {
      return null;
    }
  }

  pw.Widget _sheetRow(String label, String value, {bool big = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 110,
            child: pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: big ? 20 : 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _buildSheet({
    required String name,
    required String staffId,
    required String role,
    required String code,
  }) async {
    final school = _school;
    final primary = _pdfColor(
      school?['primary_color'] as String?,
      PdfColors.blue900,
    );
    final accent = _pdfColor(
      school?['secondary_color'] as String?,
      PdfColors.red700,
    );
    final logo = await _logoBytes(school?['logo_path'] as String?);
    final schoolName = (school?['name'] ?? 'School') as String;
    final schoolCode = (school?['code'] ?? '') as String;
    final printedOn = DateTime.now().toString().split(' ').first;

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: double.infinity,
              color: primary,
              padding: const pw.EdgeInsets.all(16),
              child: pw.Row(
                children: [
                  if (logo != null)
                    pw.SizedBox(
                      width: 48,
                      height: 48,
                      child: pw.Image(
                        pw.MemoryImage(logo),
                        fit: pw.BoxFit.contain,
                      ),
                    ),
                  if (logo != null) pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Text(
                      schoolName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            pw.Container(height: 4, color: accent),
            pw.SizedBox(height: 24),
            pw.Text(
              'Teacher login sheet',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 16),
            _sheetRow('Teacher name', name),
            _sheetRow('Role', _roleNames[role] ?? role),
            _sheetRow('School code', schoolCode),
            _sheetRow('Teacher ID', staffId),
            _sheetRow('Login code', code, big: true),
            pw.Spacer(),
            pw.Text(
              'Keep this sheet private. The login code is shown only once. Printed on $printedOn.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  Future<void> _printSheet({
    required String name,
    required String staffId,
    required String role,
    required String code,
  }) async {
    final bytes = await _buildSheet(
      name: name,
      staffId: staffId,
      role: role,
      code: code,
    );
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: 'login-$staffId',
    );
  }

  Future<void> _addStaff() async {
    final staffId = _staffId.text.trim().toLowerCase();
    final fullName = _fullName.text.trim();

    if (staffId.isEmpty || fullName.isEmpty) {
      setState(() => _error = 'Type the staff ID and full name.');
      return;
    }
    final code = _newCode();

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.functions.invoke(
        'create-staff',
        body: {
          'staffId': staffId,
          'fullName': fullName,
          'role': _role,
          'loginCode': code,
        },
      );
      _staffId.clear();
      _fullName.clear();
      await _loadStaff();
      if (mounted) {
        setState(
          () => _notice =
              '$fullName was added. The login code is on the sheet and is shown only once. If you cancel printing, use Reset code later.',
        );
      }
      await _printSheet(
        name: fullName,
        staffId: staffId,
        role: _role,
        code: code,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = _errorText(e, 'Could not add staff:'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetCode(Map<String, dynamic> s) async {
    final name = '${s['full_name'] ?? ''}';
    final staffId = '${s['staff_id']}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset login code?'),
        content: Text(
          '$name will get a new login code. The old code will stop working.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final code = _newCode();
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.functions.invoke(
        'reset-staff-code',
        body: {'staffId': staffId, 'newCode': code},
      );
      if (mounted) {
        setState(
          () => _notice =
              'New login code made for $name. Print the new sheet now; the code is shown only once.',
        );
      }
      await _printSheet(
        name: name,
        staffId: staffId,
        role: '${s['role']}',
        code: code,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = _errorText(e, 'Could not reset the code:'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _roleLabel(String key) => _roleNames[key] ?? key;

  String? _roleKey(String label) {
    final wanted = label.trim().toLowerCase();
    for (final e in _roleNames.entries) {
      if (e.value.toLowerCase() == wanted) return e.key;
    }
    return null;
  }

  String _uploadErrorText(Object e) {
    try {
      final details = (e as dynamic).details;
      if (details is Map && details['problems'] is List) {
        final list = (details['problems'] as List).map((p) => '$p').join('\n');
        return 'Nothing was saved.\n$list';
      }
    } catch (_) {}
    return _errorText(e, 'Nothing was saved.');
  }

  Future<void> _downloadStaffSheet() async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final excel = Excel.createExcel();
      final sheet = excel['Staff'];
      sheet.appendRow([for (final h in _staffSheetHeaders) TextCellValue(h)]);
      final roles = excel['Roles'];
      roles.appendRow([TextCellValue('Role')]);
      for (final label in _roleNames.values) {
        roles.appendRow([TextCellValue(label)]);
      }
      final help = excel['How to fill'];
      for (final line in _staffSheetHelp) {
        help.appendRow([TextCellValue(line)]);
      }
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }
      final saved = excel.save();
      if (saved == null) throw 'The sheet could not be made.';
      final bytes = addDropdown(
        xlsx: Uint8List.fromList(saved),
        sheetName: 'Staff',
        column: 'C',
        firstRow: 2,
        lastRow: 500,
        listSheet: 'Roles',
        listLastRow: 1 + _roleNames.length,
      );
      await FileSaver.instance.saveFile(
        name: 'staff_sheet',
        bytes: bytes,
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

  Future<dynamic> _sendBatch(
    List<Map<String, dynamic>> payload, {
    required bool confirmed,
  }) {
    return Supabase.instance.client.functions.invoke(
      'create-staff-batch',
      body: {'rows': payload, 'confirmSameNames': confirmed},
    );
  }

  Future<bool> _confirmSameNames(List duplicates) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Same names found'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'These names are already in your school or appear twice in this list. Nothing has been saved yet.',
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final d in duplicates)
                      if (d is Map)
                        ListTile(
                          dense: true,
                          title: Text('Row ${d['row']}: ${d['name']}'),
                          subtitle: Text(
                            'Matches: ${(d['matches'] as List? ?? []).join(', ')}',
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'If these are different people, tap "Different people, continue". Otherwise tap Cancel and change the names.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Different people, continue'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _uploadStaffSheet() async {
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
      final sheet = excel.tables['Staff'];
      if (sheet == null) {
        throw 'The file has no Staff sheet. Use the sheet from the download button.';
      }
      final rows = sheet.rows;
      if (rows.isEmpty) throw 'The Staff sheet is empty.';
      final headers = rows.first.map(_cellText).toList();
      for (var i = 0; i < _staffSheetHeaders.length; i++) {
        if (_at(headers, i).toLowerCase() !=
            _staffSheetHeaders[i].toLowerCase()) {
          throw 'The column headings do not match the Staff sheet. Download a new sheet.';
        }
      }
      final payload = <Map<String, dynamic>>[];
      final codeByStaffId = <String, String>{};
      final people = <Map<String, String>>[];
      for (final row in rows.skip(1)) {
        final v = row.map(_cellText).toList();
        if (v.every((c) => c.isEmpty)) continue;
        final typedId = _at(v, 0).trim().toLowerCase();
        final code = typedId.isEmpty
            ? _newCode()
            : codeByStaffId.putIfAbsent(typedId, _newCode);
        final roleKey = _roleKey(_at(v, 2));
        payload.add({
          'staffId': _at(v, 0),
          'fullName': _at(v, 1),
          'role': roleKey ?? _at(v, 2),
          'loginCode': code,
        });
        people.add({
          'name': _at(v, 1),
          'id': _at(v, 0).toLowerCase(),
          'role': _at(v, 2),
          'code': code,
        });
      }
      if (payload.isEmpty) {
        throw 'No row has data, so nothing was saved. Fill in at least one teacher.';
      }
      dynamic response;
      try {
        response = await _sendBatch(payload, confirmed: false);
      } on FunctionException catch (e) {
        final details = e.details;
        if (e.status == 409 && details is Map && details['duplicates'] is List) {
          final ok = await _confirmSameNames(details['duplicates'] as List);
          if (!ok) {
            if (mounted) {
              setState(() => _error = 'Nothing was saved. Change the names, then upload again.');
            }
            return;
          }
          response = await _sendBatch(payload, confirmed: true);
        } else {
          rethrow;
        }
      }
      final created = response.data is Map ? response.data['created'] : null;
      final ids = response.data is Map ? response.data['staffIds'] : null;
      if (ids is List && ids.length == people.length) {
        for (var i = 0; i < people.length; i++) {
          people[i]['id'] = '${ids[i]}';
        }
      }
      await _loadStaff();
      if (mounted) {
        setState(
          () => _notice = '${created ?? people.length} staff members were added.',
        );
        await _showCodes(people);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _uploadErrorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCodes(List<Map<String, String>> people) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Login codes'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Print or write these down now. The codes are shown only once.',
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in people)
                      ListTile(
                        dense: true,
                        title: Text(p['name'] ?? ''),
                        subtitle: Text(
                          '${p['id']} · ${_roleLabel(p['role'] ?? '')}',
                        ),
                        trailing: SelectableText(
                          p['code'] ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => _printCodes(people),
            icon: const Icon(Icons.print_rounded),
            label: const Text('Print'),
          ),
          TextButton.icon(
            onPressed: () => _downloadCodes(people),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Download'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _codesPdf(List<Map<String, String>> people) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'Staff login codes',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: ['Full name', 'Teacher ID', 'Role', 'Login code'],
            data: [
              for (final p in people)
                [
                  p['name'] ?? '',
                  p['id'] ?? '',
                  _roleLabel(p['role'] ?? ''),
                  p['code'] ?? '',
                ],
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  Future<void> _printCodes(List<Map<String, String>> people) async {
    await Printing.layoutPdf(
      onLayout: (_) => _codesPdf(people),
      name: 'staff-login-codes',
    );
  }

  Future<void> _downloadCodes(List<Map<String, String>> people) async {
    try {
      final bytes = await _codesPdf(people);
      await FileSaver.instance.saveFile(
        name: 'staff-login-codes',
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not download the codes: $e');
      }
    }
  }

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AssignmentsScreen()),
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

  bool get _multiOn => _school?['allow_multiple_roles'] == true;

  String _roleLabels(dynamic roles) {
    final list = roles is List ? roles : const [];
    return list.map((r) => _roleNames['$r'] ?? '$r').join(', ');
  }

  Future<void> _setMultiRoles(bool on) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'admin_set_multiple_roles',
        params: {'p_school_id': _school!['id'], 'p_on': on},
      );
      await _loadSchool();
      if (mounted) {
        setState(() {
          _notice = on
              ? 'A teacher can now have more than one role.'
              : 'A teacher can have only one role.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = _errorText(e, 'Could not change the setting.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeRoles(Map<String, dynamic> s) async {
    final name = '${s['full_name'] ?? ''}';
    final staffId = '${s['staff_id']}';
    final chosen = <String>{
      for (final r in (s['roles'] as List)) '$r',
    };
    final picked = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dctx, setDialog) => AlertDialog(
          title: Text('Roles for $name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry in _roleNames.entries)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: chosen.contains(entry.key),
                  title: Text(entry.value),
                  onChanged: (v) => setDialog(() {
                    if (v == true) {
                      chosen.add(entry.key);
                    } else {
                      chosen.remove(entry.key);
                    }
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, chosen),
              child: const Text('Save roles'),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (picked.isEmpty) {
      setState(() {
        _error = 'Pick at least one role.';
        _notice = null;
      });
      return;
    }
    if (picked.length > 1 && !_multiOn) {
      setState(() {
        _error = 'Turn on "Allow more than one role per teacher" first.';
        _notice = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.rpc(
        'set_staff_roles',
        params: {
          'p_school_id': _school!['id'],
          'p_staff_id': staffId,
          'p_roles': picked.toList(),
        },
      );
      await _loadStaff();
      if (mounted) setState(() => _notice = 'Roles updated for $name.');
    } catch (e) {
      if (mounted) {
        setState(() => _error = _errorText(e, 'Could not change roles.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _staffCard(Map<String, dynamic> s, int index) {
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Brand.line),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressScale(
        child: Material(
          color: Colors.white,
          shape: shape,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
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
                        '${s['full_name'] ?? ''}',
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
                        '${s['staff_id']} · ${_roleLabels(s['roles'])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _busy ? null : () => _changeRoles(s),
                          child: const Text('Change roles'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : () => _resetCode(s),
                  style: FilledButton.styleFrom(
                    backgroundColor: Brand.softBlue,
                    foregroundColor: Brand.blue,
                    elevation: 0,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  child: const Text('Reset code'),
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
          children: [CsLogo(height: 28), SizedBox(width: 10), Text('Staff')],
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
                      Icons.badge_rounded,
                      Brand.blue,
                      Brand.softBlue,
                      'Add a teacher',
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _staffId,
                      decoration: const InputDecoration(
                        labelText: 'Staff ID, e.g. T001',
                        prefixIcon: Icon(Icons.tag_rounded, color: Brand.blue),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _fullName,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(
                          Icons.person_rounded,
                          color: Brand.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _role,
                      decoration: const InputDecoration(
                        labelText: 'Role',
                        prefixIcon: Icon(Icons.work_rounded, color: Brand.lime),
                      ),
                      items: [
                        for (final entry in _roleNames.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _role = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    _infoBox(
                      'A login code is made for the teacher and printed on a login sheet.',
                    ),
                    const SizedBox(height: 20),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _addStaff,
                        icon: const Icon(Icons.person_add_rounded),
                        label: const Text('Add staff member'),
                      ),
                    ),
                  ],
                ),
              ),
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      Icons.table_chart_rounded,
                      Brand.green,
                      Brand.softGreen,
                      'Add many teachers (Excel)',
                    ),
                    const SizedBox(height: 16),
                    for (final line in setupReadFirst)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '• $line',
                          style: const TextStyle(
                            fontSize: 14,
                            color: Brand.navy,
                          ),
                        ),
                      ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _readAgreed,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _readAgreed = v ?? false),
                      title: const Text(
                        'I have read this',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PressScale(
                      child: OutlinedButton.icon(
                        onPressed: _busy || !_readAgreed
                            ? null
                            : _downloadStaffSheet,
                        icon: const Icon(Icons.file_download_rounded),
                        label: const Text('Download staff sheet'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy || !_readAgreed
                            ? null
                            : _uploadStaffSheet,
                        icon: const Icon(Icons.file_upload_rounded),
                        label: const Text('Upload filled sheet'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      Icons.layers_rounded,
                      Brand.lime,
                      Brand.softGreen,
                      'Roles',
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _multiOn,
                      onChanged: _busy ? null : (v) => _setMultiRoles(v),
                      title: const Text(
                        'Allow more than one role per teacher',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      subtitle: const Text(
                        'Off: one role per teacher. On: one teacher can hold more than one role.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _sectionTitle('Staff list (${_staff.length})'),
              if (_staff.isEmpty) _infoBox('No staff added yet.'),
              for (var i = 0; i < _staff.length; i++) _staffCard(_staff[i], i),
              const SizedBox(height: 24),
              PressScale(
                child: OutlinedButton.icon(
                  onPressed: _continue,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continue'),
                ),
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
        ),
      ),
    );
  }
}
