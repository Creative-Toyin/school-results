import 'package:flutter/material.dart';

import 'teacher_score_service.dart';
import 'teacher_report_screen.dart';
import 'teacher_excel_screen.dart';

const _navy = Color(0xFF0B2A4F);
String _str(Object? v) => v == null ? '' : v.toString();

class TeacherScoreScreen extends StatefulWidget {
  const TeacherScoreScreen({super.key});

  @override
  State<TeacherScoreScreen> createState() => _TeacherScoreScreenState();
}

class _TeacherScoreScreenState extends State<TeacherScoreScreen> {
  final _svc = TeacherScoreService();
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
      _rows = await _svc.teacherHome();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final openReport = _rows.isEmpty
        ? null
        : _rows.first['open_report'] as String?;
    final activeTerm = _rows.isEmpty
        ? null
        : _rows.first['active_term'] as String?;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My subjects'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Score sheet',
            icon: const Icon(Icons.table_chart_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TeacherExcelScreen()),
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!),
              ),
            )
          : _rows.isEmpty
          ? const Center(child: Text('No subjects assigned to you.'))
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Text(
                  'Active term: ${activeTerm ?? 'none'} · Open report: ${openReport ?? 'none'}',
                ),
                const SizedBox(height: 12),
                for (final r in _rows) _subjectCard(r, openReport, activeTerm),
              ],
            ),
    );
  }

  Widget _subjectCard(
    Map<String, dynamic> r,
    String? openReport,
    String? activeTerm,
  ) {
    final canHalf = openReport == 'half' && activeTerm != null;
    final canFull = openReport == 'full' && activeTerm != null;
    final canView = openReport != null && activeTerm != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${r['class_name']} · ${r['subject_name']}',
              style: const TextStyle(fontWeight: FontWeight.w700, color: _navy),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: canHalf ? () => _open(r, 'half', activeTerm) : null,
              child: const Text('Half term report'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: canFull ? () => _open(r, 'full', activeTerm) : null,
              child: const Text('Full term report'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: canView
                  ? () => _openReport(r, openReport, activeTerm)
                  : null,
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('View report and submit'),
            ),
          ],
        ),
      ),
    );
  }

  void _openReport(Map<String, dynamic> r, String report, String term) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherReportScreen(
          title: '${r['class_name']} · ${r['subject_name']}',
          classId: r['class_id'] as String,
          subjectId: r['subject_id'] as String,
          term: term,
          report: report,
        ),
      ),
    );
  }

  void _open(Map<String, dynamic> r, String report, String term) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScoreSheetScreen(
          title: '${r['class_name']} · ${r['subject_name']}',
          classId: r['class_id'] as String,
          subjectId: r['subject_id'] as String,
          term: term,
          report: report,
        ),
      ),
    );
  }
}

class ScoreSheetScreen extends StatefulWidget {
  final String title;
  final String classId;
  final String subjectId;
  final String term;
  final String report;

  const ScoreSheetScreen({
    super.key,
    required this.title,
    required this.classId,
    required this.subjectId,
    required this.term,
    required this.report,
  });

  @override
  State<ScoreSheetScreen> createState() => _ScoreSheetScreenState();
}

class _ScoreSheetScreenState extends State<ScoreSheetScreen> {
  final _svc = TeacherScoreService();
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<Map<String, dynamic>> _students = [];
  final Map<String, Map<String, TextEditingController>> _ctrl = {};

  bool get _full => widget.report == 'full';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final m in _ctrl.values) {
      for (final c in m.values) {
        c.dispose();
      }
    }
    _ctrl.clear();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _svc.scoreSheet(
        classId: widget.classId,
        subjectId: widget.subjectId,
        term: widget.term,
      );
      _disposeControllers();
      for (final s in rows) {
        _ctrl[s['student_id'] as String] = {
          'ca1': TextEditingController(text: _str(s['ca1'])),
          'ca2': TextEditingController(text: _str(s['ca2'])),
          'ca3': TextEditingController(text: _str(s['ca3'])),
          'ca4': TextEditingController(text: _str(s['ca4'])),
          'exam': TextEditingController(text: _str(s['exam'])),
        };
      }
      _students = rows;
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    var saved = 0;
    var incomplete = 0;
    try {
      for (final s in _students) {
        final c = _ctrl[s['student_id'] as String]!;
        final ca1 = num.tryParse(c['ca1']!.text.trim());
        final ca2 = num.tryParse(c['ca2']!.text.trim());
        final ca3 = _full ? num.tryParse(c['ca3']!.text.trim()) : null;
        final ca4 = _full ? num.tryParse(c['ca4']!.text.trim()) : null;
        final exam = _full ? num.tryParse(c['exam']!.text.trim()) : null;
        final complete =
            ca1 != null &&
            ca2 != null &&
            (!_full || (ca3 != null && ca4 != null && exam != null));
        if (!complete) {
          incomplete++;
          continue;
        }
        await _svc.saveScore(
          studentId: s['student_id'] as String,
          classId: widget.classId,
          subjectId: widget.subjectId,
          term: widget.term,
          report: widget.report,
          ca1: ca1,
          ca2: ca2,
          ca3: ca3,
          ca4: ca4,
          exam: exam,
        );
        saved++;
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved $saved. Not saved because incomplete: $incomplete.',
          ),
        ),
      );
    }
    if (saved > 0) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.title} · ${_full ? 'Full' : 'Half'} term'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [for (final s in _students) _studentRow(s)],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving...' : 'Save scores'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _studentRow(Map<String, dynamic> s) {
    final c = _ctrl[s['student_id'] as String]!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${s['full_name'] ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              '${s['admission_no'] ?? ''}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _field('CA 1 /5', c['ca1']!),
                _field('CA 2 /5', c['ca2']!),
                if (_full) _field('CA 3 /5', c['ca3']!),
                if (_full) _field('CA 4 /5', c['ca4']!),
                if (_full) _field('Exam /80', c['exam']!),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c) {
    return SizedBox(
      width: 110,
      child: TextField(
        controller: c,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
