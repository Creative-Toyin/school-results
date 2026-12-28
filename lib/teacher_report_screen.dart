import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme/app_theme.dart';
import 'teacher_report_service.dart';

class TeacherReportScreen extends StatefulWidget {
  final String classId;
  final String subjectId;
  final String term;
  final String report;
  final String title;

  const TeacherReportScreen({
    super.key,
    required this.classId,
    required this.subjectId,
    required this.term,
    required this.report,
    required this.title,
  });

  @override
  State<TeacherReportScreen> createState() => _TeacherReportScreenState();
}

class _TeacherReportScreenState extends State<TeacherReportScreen> {
  final _service = TeacherReportService();
  List<TeacherReportRow> _rows = [];
  List<Map<String, dynamic>> _flags = [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  bool get _isFull => widget.report == 'full';

  String get _stage => _rows.isEmpty ? 'submitted' : _rows.first.reportStage;

  int get _stageIndex {
    switch (_stage) {
      case 'sme_vetting':
        return 1;
      case 'principal':
        return 2;
      case 'published':
        return 3;
      default:
        return 0;
    }
  }

  String get _stageText {
    switch (_stage) {
      case 'sme_vetting':
        return 'Being vetted';
      case 'principal':
        return 'With the principal';
      case 'published':
        return 'Published';
      default:
        return 'Submitted';
    }
  }

  bool get _canSubmit =>
      _stage == 'submitted' && _rows.isNotEmpty && !_submitting;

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
      final rows = await _service.reportView(
        classId: widget.classId,
        subjectId: widget.subjectId,
        term: widget.term,
        report: widget.report,
      );
      final flagRows = await Supabase.instance.client.rpc(
        'report_flags_list',
        params: {
          'p_class_id': widget.classId,
          'p_subject_id': widget.subjectId,
          'p_term': widget.term,
          'p_report': widget.report,
        },
      ) as List;
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _flags = flagRows
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the report. $e';
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await _service.submitReport(
        classId: widget.classId,
        subjectId: widget.subjectId,
        term: widget.term,
        report: widget.report,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Report submitted.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not submit. $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _flag(TeacherReportRow r) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Flag ${r.studentName}'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'What is wrong with this score?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Raise flag'),
          ),
        ],
      ),
    );
    if (note == null || note.isEmpty) return;

    try {
      await Supabase.instance.client.rpc(
        'raise_report_flag',
        params: {
          'p_class_id': widget.classId,
          'p_subject_id': widget.subjectId,
          'p_term': widget.term,
          'p_report': widget.report,
          'p_student_id': r.studentId,
          'p_note': note,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Flag raised.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not raise flag. $e')));
    }
  }

  Future<void> _resolve(String flagId) async {
    try {
      await Supabase.instance.client.rpc(
        'resolve_report_flag',
        params: {'p_flag_id': flagId},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Flag resolved.')));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not resolve flag. $e')));
    }
  }

  String _fmt(double v) {
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  Widget _stageTracker() {
    const labels = ['Submitted', 'Vetting', 'Principal', 'Published'];
    return Row(
      children: List.generate(labels.length, (i) {
        final done = i <= _stageIndex;
        return Expanded(
          child: Column(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: done ? Brand.green : Brand.line,
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: done ? Colors.white : Brand.muted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                labels[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: done ? Brand.navy : Brand.muted,
                  fontWeight: done ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _summary() {
    final flags = _rows.fold<int>(0, (sum, r) => sum + r.openFlags);
    final approved = _rows.isNotEmpty && _rows.first.principalApproved;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status: $_stageText',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text('Students: ${_rows.length}'),
          Text('Open flags: $flags'),
          Text('Principal approved: ${approved ? 'Yes' : 'No'}'),
        ],
      ),
    );
  }

  Widget _flagsList() {
    if (_flags.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Open flags',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final f in _flags) ...[
            const SizedBox(height: 10),
            Text(
              f['student_name']?.toString() ?? '',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(f['note']?.toString() ?? ''),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _resolve(f['id'].toString()),
                child: const Text('Resolve'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  DataCell _cell(String text) => DataCell(Text(text));

  Widget _table() {
    final columns = <DataColumn>[
      const DataColumn(label: Text('Student')),
      const DataColumn(label: Text('CA1 /5'), numeric: true),
      const DataColumn(label: Text('CA2 /5'), numeric: true),
      if (_isFull) ...const [
        DataColumn(label: Text('Other CA /10'), numeric: true),
        DataColumn(label: Text('Exam /80'), numeric: true),
        DataColumn(label: Text('Total /100'), numeric: true),
      ] else ...const [
        DataColumn(label: Text('Half /10'), numeric: true),
        DataColumn(label: Text('Printed'), numeric: true),
      ],
      const DataColumn(label: Text('Flags'), numeric: true),
      const DataColumn(label: Text('Flag')),
    ];

    final rows = _rows.map((r) {
      final scoreCells = _isFull
          ? [
              _cell(_fmt(r.otherCa)),
              _cell(_fmt(r.exam)),
              _cell(_fmt(r.fullTotal)),
            ]
          : [_cell(_fmt(r.halfTotal)), _cell(_fmt(r.printedHalf))];
      return DataRow(
        cells: [
          _cell(r.studentName),
          _cell(_fmt(r.ca1)),
          _cell(_fmt(r.ca2)),
          ...scoreCells,
          _cell(r.openFlags.toString()),
          DataCell(
            IconButton(
              icon: const Icon(Icons.flag_outlined),
              tooltip: 'Raise a flag',
              onPressed: () => _flag(r),
            ),
          ),
        ],
      );
    }).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(columns: columns, rows: rows),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (_rows.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No students found for this report yet.'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _stageTracker(),
        const SizedBox(height: 16),
        _summary(),
        const SizedBox(height: 16),
        _flagsList(),
        if (_flags.isNotEmpty) const SizedBox(height: 16),
        _table(),
        const SizedBox(height: 16),
        if (_canSubmit)
          FilledButton(
            onPressed: _submit,
            child: const Text('Submit report to vetting'),
          ),
        if (_submitting)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
      ),
      body: _body(),
    );
  }
}
