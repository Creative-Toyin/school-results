import 'package:flutter/material.dart';

import 'admin_term_service.dart';
import 'theme/app_theme.dart';

class AdminTermScreen extends StatefulWidget {
  const AdminTermScreen({super.key});

  @override
  State<AdminTermScreen> createState() => _AdminTermScreenState();
}

class _AdminTermScreenState extends State<AdminTermScreen> {
  final _service = AdminTermService();
  String? _activeTerm;
  String? _openReport;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  static const _terms = {
    'first': 'First',
    'second': 'Second',
    'third': 'Third',
  };

  static const _reports = {'none': 'None', 'half': 'Half', 'full': 'Full'};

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
      final state = await _service.load();
      if (!mounted) return;
      setState(() {
        _activeTerm = state.activeTerm;
        _openReport = state.openReport;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load terms. $e';
        _loading = false;
      });
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _setTerm(String term) async {
    setState(() => _saving = true);
    try {
      await _service.setActiveTerm(term);
      if (!mounted) return;
      _snack('Active term set to ${_terms[term]}.');
      await _load();
    } catch (e) {
      if (mounted) _snack('Could not set term. $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setReport(String key) async {
    final value = key == 'none' ? null : key;
    setState(() => _saving = true);
    try {
      await _service.setOpenReport(value);
      if (!mounted) return;
      _snack(
        value == null
            ? 'No report is open now.'
            : '${_reports[key]} term report is now open.',
      );
      await _load();
    } catch (e) {
      if (mounted) _snack('Could not change the open report. $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _card({
    required String title,
    required String help,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Brand.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(help, style: const TextStyle(fontSize: 13, color: Brand.muted)),
          const SizedBox(height: 14),
          child,
        ],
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(
          title: 'Active term',
          help: 'Teachers enter scores for the active term.',
          child: SegmentedButton<String>(
            emptySelectionAllowed: true,
            segments: [
              for (final e in _terms.entries)
                ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: _activeTerm == null ? <String>{} : {_activeTerm!},
            onSelectionChanged: _saving
                ? null
                : (s) {
                    if (s.isNotEmpty) _setTerm(s.first);
                  },
          ),
        ),
        const SizedBox(height: 16),
        _card(
          title: 'Open report',
          help: 'Only one report is open at a time. Choose None to close it.',
          child: SegmentedButton<String>(
            segments: [
              for (final e in _reports.entries)
                ButtonSegment(value: e.key, label: Text(e.value)),
            ],
            selected: {_openReport ?? 'none'},
            onSelectionChanged: _saving ? null : (s) => _setReport(s.first),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Current: ${_activeTerm ?? 'no term set'} · '
          'Open report: ${_openReport ?? 'none'}',
          style: const TextStyle(color: Brand.muted),
        ),
        if (_saving)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Terms and reports'),
        backgroundColor: Brand.navy,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _body(),
        ),
      ),
    );
  }
}
