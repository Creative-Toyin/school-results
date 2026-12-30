import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'principal_review_service.dart';
import 'teacher_report_screen.dart';
import 'theme/app_theme.dart';

class PrincipalReviewScreen extends StatefulWidget {
  const PrincipalReviewScreen({super.key});

  @override
  State<PrincipalReviewScreen> createState() => _PrincipalReviewScreenState();
}

class _PrincipalReviewScreenState extends State<PrincipalReviewScreen> {
  final _svc = PrincipalReviewService();
  List<PrincipalReportRow> _rows = [];
  List<PrincipalTeacher> _teachers = [];
  final Map<String, String> _picked = {};
  bool _loading = true;
  bool _busy = false;
  bool _isAdmin = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _key(PrincipalReportRow r) =>
      '${r.classId}|${r.subjectId}|${r.term}|${r.report}';

  String _stageText(PrincipalReportRow r) {
    if (r.stage == 'sme_vetting') return 'Being vetted';
    if (r.stage == 'principal' && r.principalApproved) {
      return 'Approved, ready to publish';
    }
    if (r.stage == 'principal') return 'With principal';
    if (r.stage == 'published') return 'Published';
    return 'Submitted';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _svc.reviewList();
      final teachers = await _svc.teacherList();
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final membership = await Supabase.instance.client
          .from('school_members')
          .select('role')
          .eq('user_id', userId)
          .limit(1)
          .single();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _teachers = teachers;
        _isAdmin = membership['role'] == 'admin';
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

  void _openReport(PrincipalReportRow r) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherReportScreen(
          classId: r.classId,
          subjectId: r.subjectId,
          term: r.term,
          report: r.report,
          title: '${r.className} · ${r.subjectName}',
        ),
      ),
    ).then((_) {
      if (mounted) _load();
    });
  }

  Widget _card(PrincipalReportRow r) {
    final key = _key(r);
    final picked = _picked[key];
    final canAssign = r.stage == 'submitted' || r.stage == 'sme_vetting';
    final canDecide = r.stage == 'principal' && !r.principalApproved;
    final canPublish =
        r.stage == 'principal' && r.principalApproved && _isAdmin;
    final waitingForAdmin =
        r.stage == 'principal' && r.principalApproved && !_isAdmin;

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
              '${r.report == 'full' ? 'Full' : 'Half'} term · ${_stageText(r)}',
            ),
            Text('Vetter: ${r.vetterName ?? 'not assigned'}'),
            Text('Open flags: ${r.openFlags}'),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _openReport(r),
              child: const Text('View report and flags'),
            ),
            if (canAssign) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: picked,
                decoration: const InputDecoration(
                  labelText: 'Choose vetter',
                  isDense: true,
                ),
                items: [
                  for (final t in _teachers)
                    DropdownMenuItem(value: t.userId, child: Text(t.fullName)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _picked[key] = v);
                },
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: (_busy || picked == null)
                    ? null
                    : () => _act(
                        () => _svc.assignVetter(
                          classId: r.classId,
                          subjectId: r.subjectId,
                          term: r.term,
                          report: r.report,
                          vetterId: picked,
                        ),
                        'Vetter assigned.',
                      ),
                child: Text(
                  r.stage == 'sme_vetting' ? 'Change vetter' : 'Assign vetter',
                ),
              ),
            ],
            if (canDecide) ...[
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
                child: const Text('Send back'),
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
                          decision: 'approve',
                        ),
                        'Report approved.',
                      ),
                child: const Text('Approve'),
              ),
            ],
            if (waitingForAdmin) ...[
              const SizedBox(height: 8),
              const Text('Approved. Waiting for the admin to publish.'),
            ],
            if (canPublish) ...[
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _act(
                        () => _svc.publish(
                          classId: r.classId,
                          subjectId: r.subjectId,
                          term: r.term,
                          report: r.report,
                        ),
                        'Results published.',
                      ),
                child: const Text('Publish results'),
              ),
            ],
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
          child: Text('No reports to review yet.'),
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
        title: const Text('Report reviews'),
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
