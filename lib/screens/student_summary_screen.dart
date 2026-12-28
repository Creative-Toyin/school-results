import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'student_detail_screen.dart';

num? _num(dynamic v) => v == null ? null : num.tryParse('$v');

class StudentSummaryScreen extends StatefulWidget {
  const StudentSummaryScreen({super.key});

  @override
  State<StudentSummaryScreen> createState() => _StudentSummaryScreenState();
}

class _StudentSummaryScreenState extends State<StudentSummaryScreen> {
  bool _loading = true;
  String? _error;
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
      final data = await Supabase.instance.client.rpc(
        'admin_student_summary',
        params: {'p_term': 'first'},
      );
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data as List);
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

  String _fmt(dynamic v) {
    final n = _num(v);
    return n == null ? '-' : n.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Students (summary)'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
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
    if (_rows.isEmpty) {
      return const Center(child: Text('No scores found for this term.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _rows.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final r = _rows[i];
        final pos = r['full_position'];
        return ListTile(
          title: Text('${r['student_name']}'),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentDetailScreen(
                studentId: '${r['student_id']}',
                studentName: '${r['student_name']}',
                classId: '${r['class_id']}',
                className: '${r['class_name']}',
              ),
            ),
          ),
          subtitle: Text(
            '${r['class_name']} · ${r['subjects_count']} subjects · '
            'Half avg ${_fmt(r['half_average'])} · '
            'Full avg ${_fmt(r['full_average'])}',
          ),
          trailing: Text(pos == null ? 'Pending' : 'Pos $pos'),
        );
      },
    );
  }
}
