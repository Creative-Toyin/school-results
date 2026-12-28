import 'package:flutter/material.dart';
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
