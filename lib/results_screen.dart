import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/student_summary_screen.dart';
import 'screens/class_summary_screen.dart';
import 'screens/broadsheet_screen.dart';
import 'screens/results_charts_screen.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

num _n(dynamic v) => num.tryParse('$v') ?? 0;

String _v(dynamic v) => v == null ? '-' : '$v';

bool _fullDone(Map<String, dynamic> r) =>
    r['other_ca'] != null && r['exam'] != null;

String _fullLabel(Map<String, dynamic> r) =>
    _fullDone(r) ? '${r['full_term_total']}' : 'Pending';

const _term = 'first';

class _ResultsScreenState extends State<ResultsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  bool _halfReady = false;
  bool _fullOpen = false;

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
      final data = await client.rpc(
        'admin_results_rows',
        params: {'p_term': _term},
      );
      final gate = await client.rpc(
        'admin_term_gate',
        params: {'p_term': _term},
      );
      if (!mounted) return;
      final g = (gate as List).first as Map<String, dynamic>;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data as List);
        _halfReady = g['half_ready'] == true;
        _fullOpen = g['full_open'] == true;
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

  Future<void> _setFullOpen(bool open) async {
    try {
      await Supabase.instance.client.rpc(
        'admin_set_full_term_open',
        params: {'p_term': _term, 'p_open': open},
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Results (data check)'),
        actions: [
          IconButton(
            tooltip: 'Classes',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClassSummaryScreen()),
            ),
            icon: const Icon(Icons.groups_rounded),
          ),
          IconButton(
            tooltip: 'Broadsheet',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BroadsheetScreen()),
            ),
            icon: const Icon(Icons.table_chart_rounded),
          ),
          IconButton(
            tooltip: 'Charts',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ResultsChartsScreen()),
            ),
            icon: const Icon(Icons.bar_chart_rounded),
          ),
          IconButton(
            tooltip: 'Students',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const StudentSummaryScreen()),
            ),
            icon: const Icon(Icons.people_rounded),
          ),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: Column(
        children: [
          if (!_loading && _error == null) _gateCard(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _gateCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Half term complete: ${_halfReady ? 'Yes' : 'No'}'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Open full term'),
            subtitle: Text(
              _halfReady
                  ? 'You can open full term now.'
                  : 'Half term must be complete first.',
            ),
            value: _fullOpen,
            onChanged: _setFullOpen,
          ),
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
        child: SelectableText(_error!),
      );
    }
    if (_rows.isEmpty) {
      return const Center(child: Text('No scores found for this term.'));
    }
    final done = _rows.where(_fullDone).toList();
    final avgText = done.isEmpty
        ? 'no full-term results yet'
        : 'average full term ${(done.fold<num>(0, (s, r) => s + _n(r['full_term_total'])) / done.length).toStringAsFixed(1)}';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('${_rows.length} scores · $avgText'),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: _rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final r = _rows[i];
              return ListTile(
                title: Text('${r['student_name']} · ${r['subject_name']}'),
                subtitle: Text(
                  '${r['class_name']} · CA1 ${_v(r['ca1'])} · CA2 ${_v(r['ca2'])} · '
                  'CA3+4 ${_v(r['other_ca'])} · Exam ${_v(r['exam'])}',
                ),
                trailing: Text(
                  'H ${r['half_term_total']} / F ${_fullLabel(r)}',
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
