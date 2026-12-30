import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StudentDetailScreen extends StatefulWidget {
  final String studentId;
  final String studentName;
  final String classId;
  final String className;

  const StudentDetailScreen({
    super.key,
    required this.studentId,
    required this.studentName,
    required this.classId,
    required this.className,
  });

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _subjects = [];
  List<Map<String, dynamic>> _fullBands = [];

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
      final schoolId = membership['school_id'] as String;

      final cls = await client
          .from('classes')
          .select('level')
          .eq('id', widget.classId)
          .single();
      final level = cls['level'] as String;

      final results = await client.rpc(
        'admin_results_rows',
        params: {'p_term': 'first'},
      );
      final mine = List<Map<String, dynamic>>.from(results as List)
          .where((r) => r['student_id'] == widget.studentId)
          .toList();

      final bands = await client
          .from('grade_bands')
          .select('code, min_score, remark')
          .eq('school_id', schoolId)
          .eq('level', level)
          .eq('scale', 'full')
          .order('min_score', ascending: false);

      if (!mounted) return;
      setState(() {
        _subjects = mine;
        _fullBands = List<Map<String, dynamic>>.from(bands);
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

  num? _n(dynamic v) => v == null ? null : num.tryParse('$v');

  String _fmt(num? v) {
    if (v == null) return '-';
    return v % 1 == 0 ? v.toInt().toString() : v.toString();
  }

  bool _fullDone(Map<String, dynamic> r) =>
      r['other_ca'] != null && r['exam'] != null;

  Map<String, String>? _grade(num score) {
    for (final b in _fullBands) {
      final min = num.tryParse('${b['min_score']}') ?? 0;
      if (score >= min) {
        return {'code': '${b['code']}', 'remark': '${b['remark']}'};
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.studentName)),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText(_error!),
      );
    }
    if (_subjects.isEmpty) {
      return const Center(child: Text('No scores for this student yet.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${widget.className} · First term',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _table(),
        const SizedBox(height: 16),
        _summary(),
      ],
    );
  }

  Widget _table() {
    final rows = _subjects.map((r) {
      final done = _fullDone(r);
      final ca1 = _n(r['ca1']);
      final ca2 = _n(r['ca2']);
      final ca3 = _n(r['ca3']);
      final ca4 = _n(r['ca4']);
      final caSum = (ca1 != null && ca2 != null && ca3 != null && ca4 != null)
          ? ca1 + ca2 + ca3 + ca4
          : null;
      final total = done ? _n(r['full_term_total']) : null;
      final g = total == null ? null : _grade(total);
      return DataRow(
        cells: [
          DataCell(Text('${r['subject_name']}')),
          DataCell(Text(_fmt(ca1))),
          DataCell(Text(_fmt(ca2))),
          DataCell(Text(_fmt(ca3))),
          DataCell(Text(_fmt(ca4))),
          DataCell(Text(_fmt(caSum))),
          DataCell(Text(done ? _fmt(_n(r['exam'])) : '-')),
          DataCell(Text(total == null ? 'Pending' : _fmt(total))),
          DataCell(Text(g?['code'] ?? '-')),
          DataCell(Text(g?['remark'] ?? '-')),
        ],
      );
    }).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 18,
        columns: const [
          DataColumn(label: Text('Subject')),
          DataColumn(label: Text('CA 1 /5'), numeric: true),
          DataColumn(label: Text('CA 2 /5'), numeric: true),
          DataColumn(label: Text('CA 3 /5'), numeric: true),
          DataColumn(label: Text('CA 4 /5'), numeric: true),
          DataColumn(label: Text('Total CA /20'), numeric: true),
          DataColumn(label: Text('Exam /80'), numeric: true),
          DataColumn(label: Text('Total /100'), numeric: true),
          DataColumn(label: Text('Grade')),
          DataColumn(label: Text('Remarks')),
        ],
        rows: rows,
      ),
    );
  }

  Widget _summary() {
    final allDone = _subjects.every(_fullDone);
    if (!allDone) {
      return const Text(
        'Total and average appear when every subject is complete.',
      );
    }
    final total = _subjects.fold<num>(
      0,
      (sum, r) => sum + (_n(r['full_term_total']) ?? 0),
    );
    final avg = total / _subjects.length;
    return Text(
      'Total ${_fmt(total)} · Average ${avg.toStringAsFixed(2)}%',
      style: const TextStyle(fontWeight: FontWeight.w700),
    );
  }
}
