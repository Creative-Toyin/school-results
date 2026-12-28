import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'teacher_report_screen.dart';
import 'vetting_service.dart';

class VettingScreen extends StatefulWidget {
  const VettingScreen({super.key});

  @override
  State<VettingScreen> createState() => _VettingScreenState();
}

class _VettingScreenState extends State<VettingScreen> {
  final _svc = VettingService();
  List<VettingRow> _rows = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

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
      final rows = await _svc.vettingList();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load reports. $e';
        _loading = false;
      });
    }
  }

  Future<void> _act(Future<void> Function() action, String doneText) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(doneText)));
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save. $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _viewReport(VettingRow r) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherReportScreen(
          title: '${r.className} · ${r.subjectName}',
          classId: r.classId,
          subjectId: r.subjectId,
          term: r.term,
          report: r.report,
        ),
      ),
    );
  }

  Widget _card(VettingRow r) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${r.className} · ${r.subjectName}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Brand.navy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${r.report == 'full' ? 'Full' : 'Half'} term · Teacher: ${r.ownerName}',
            ),
            Text('Open flags: ${r.openFlags}'),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _viewReport(r),
              child: const Text('View report'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _act(
                      () => _svc.decide(
                        classId: r.classId,
                        subjectId: r.subjectId,
                        term: r.term,
                        report: r.report,
                        decision: 'return',
                      ),
                      'Sent back to the teacher.',
                    ),
              child: const Text('Send back to teacher'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _act(
                      () => _svc.decide(
                        classId: r.classId,
                        subjectId: r.subjectId,
                        term: r.term,
                        report: r.report,
                        decision: 'pass',
                      ),
                      'Passed to the principal.',
                    ),
              child: const Text('Pass to principal'),
            ),
          ],
        ),
      ),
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
          child: Text('No reports waiting for your vetting.'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final r in _rows) ...[_card(r), const SizedBox(height: 10)],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports to vet'),
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _busy ? null : _load,
          ),
        ],
      ),
      body: _body(),
    );
  }
}
