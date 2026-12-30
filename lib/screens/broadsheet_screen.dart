import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

num? _n(dynamic v) => v == null ? null : num.tryParse('$v');

String _fmt(dynamic v) {
  final n = _n(v);
  return n == null ? '-' : n.toStringAsFixed(1);
}

class BroadsheetScreen extends StatefulWidget {
  const BroadsheetScreen({super.key});

  @override
  State<BroadsheetScreen> createState() => _BroadsheetScreenState();
}

class _BroadsheetScreenState extends State<BroadsheetScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _results = [];
  List<Map<String, dynamic>> _summary = [];
  String? _classId;
  Map<String, dynamic>? _school;
  Uint8List? _logo;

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
          .select(
            'name, address, phone, contact_email, logo_path, primary_color',
          )
          .eq('id', membership['school_id'])
          .single();

      Uint8List? logo;
      final logoPath = school['logo_path'] as String?;
      if (logoPath != null) {
        try {
          logo = await client.storage.from('school-logos').download(logoPath);
        } catch (_) {
          logo = null;
        }
      }

      final results = await client.rpc(
        'admin_results_rows',
        params: {'p_term': 'first'},
      );
      final summary = await client.rpc(
        'admin_student_summary',
        params: {'p_term': 'first'},
      );
      if (!mounted) return;
      final sums = List<Map<String, dynamic>>.from(summary as List);
      setState(() {
        _school = school;
        _logo = logo;
        _results = List<Map<String, dynamic>>.from(results as List);
        _summary = sums;
        if (_classId == null && sums.isNotEmpty) {
          _classId = '${sums.first['class_id']}';
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _students =>
      _summary.where((s) => '${s['class_id']}' == _classId).toList();

  List<String> get _subjects {
    final names = <String>{};
    for (final r in _results) {
      if ('${r['class_id']}' == _classId) {
        names.add('${r['subject_name']}');
      }
    }
    return names.toList()..sort();
  }

  String _className() {
    for (final s in _summary) {
      if ('${s['class_id']}' == _classId) return '${s['class_name']}';
    }
    return '';
  }

  String _cell(String studentId, String subject) {
    final matches = _results.where(
      (r) =>
          '${r['student_id']}' == studentId &&
          '${r['subject_name']}' == subject &&
          '${r['class_id']}' == _classId,
    );
    if (matches.isEmpty) return '-';
    final r = matches.first;
    final done = r['other_ca'] != null && r['exam'] != null;
    return done ? '${r['full_term_total']}' : 'Pending';
  }

  Future<Uint8List> _buildPdf() async {
    final school = _school ?? <String, dynamic>{};
    final primary = PdfColor.fromHex(
      (school['primary_color'] as String?) ?? '#0A5DB5',
    );
    final subjects = _subjects;
    final students = _students;
    final logo = _logo == null ? null : pw.MemoryImage(_logo!);
    final details = [
      (school['address'] as String?) ?? '',
      [
        (school['phone'] as String?) ?? '',
        (school['contact_email'] as String?) ?? '',
      ].where((x) => x.isNotEmpty).join(' · '),
    ].where((x) => x.isNotEmpty).join('\n');

    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (logo != null)
                  pw.SizedBox(
                    width: 60,
                    height: 60,
                    child: pw.Image(logo, fit: pw.BoxFit.contain),
                  ),
                if (logo != null) pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        '${school['name'] ?? ''}',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                          color: primary,
                        ),
                      ),
                      if (details.isNotEmpty)
                        pw.Text(
                          details,
                          style: const pw.TextStyle(fontSize: 9),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Class broadsheet · ${_className()} · First term (full term totals)',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
          ],
        ),
        build: (ctx) => [
          pw.TableHelper.fromTextArray(
            headers: ['Student', ...subjects, 'Avg', 'Pos'],
            data: [
              for (final s in students)
                [
                  '${s['student_name']}',
                  for (final sub in subjects) _cell('${s['student_id']}', sub),
                  _fmt(s['full_average']),
                  s['full_position'] == null
                      ? 'Pending'
                      : '${s['full_position']}',
                ],
            ],
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            headerDecoration: pw.BoxDecoration(color: primary),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignment: pw.Alignment.center,
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          ),
        ],
      ),
    );
    return doc.save();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not make the PDF: $e')));
    }
  }

  Future<void> _print() async {
    await Printing.layoutPdf(
      onLayout: (_) => _buildPdf(),
      name: 'broadsheet-${_className()}.pdf',
    );
  }

  Future<void> _share() async {
    final bytes = await _buildPdf();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'broadsheet-${_className()}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final classes = <String, String>{};
    for (final s in _summary) {
      classes['${s['class_id']}'] = '${s['class_name']}';
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Broadsheet'),
        actions: [
          IconButton(
            tooltip: 'Print',
            onPressed: _classId == null ? null : () => _run(_print),
            icon: const Icon(Icons.print_rounded),
          ),
          IconButton(
            tooltip: 'Share as PDF',
            onPressed: _classId == null ? null : () => _run(_share),
            icon: const Icon(Icons.picture_as_pdf_rounded),
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _body(classes),
    );
  }

  Widget _body(Map<String, String> classes) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText(_error!),
      );
    }
    if (classes.isEmpty) {
      return const Center(child: Text('No scores found for this term.'));
    }
    final subjects = _subjects;
    final students = _students;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: DropdownButton<String>(
            value: _classId,
            items: [
              for (final e in classes.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _classId = v),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  const DataColumn(label: Text('Student')),
                  for (final s in subjects) DataColumn(label: Text(s)),
                  const DataColumn(label: Text('Avg')),
                  const DataColumn(label: Text('Pos')),
                ],
                rows: [
                  for (final s in students)
                    DataRow(
                      cells: [
                        DataCell(Text('${s['student_name']}')),
                        for (final sub in subjects)
                          DataCell(Text(_cell('${s['student_id']}', sub))),
                        DataCell(Text(_fmt(s['full_average']))),
                        DataCell(
                          Text(
                            s['full_position'] == null
                                ? 'Pending'
                                : '${s['full_position']}',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
