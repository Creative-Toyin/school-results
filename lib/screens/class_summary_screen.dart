import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

num? _num(dynamic v) => v == null ? null : num.tryParse('$v');

String _fmt(num? n) => n == null ? '-' : n.toStringAsFixed(1);

class ClassSummaryScreen extends StatefulWidget {
  const ClassSummaryScreen({super.key});

  @override
  State<ClassSummaryScreen> createState() => _ClassSummaryScreenState();
}

class _ClassSummaryScreenState extends State<ClassSummaryScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _classes = [];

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
      final rows = List<Map<String, dynamic>>.from(data as List);
      final groups = <String, List<Map<String, dynamic>>>{};
      for (final r in rows) {
        final name = '${r['class_name']}';
        groups.putIfAbsent(name, () => []).add(r);
      }
      final classes =
          groups.entries.map<Map<String, dynamic>>((e) {
            final scores = e.value
                .map((r) => _num(r['full_average']))
                .whereType<num>()
                .toList();
            final num? avg = scores.isEmpty
                ? null
                : scores.reduce((a, b) => a + b) / scores.length;
            final num? highest = scores.isEmpty
                ? null
                : scores.reduce((a, b) => a > b ? a : b);
            final num? lowest = scores.isEmpty
                ? null
                : scores.reduce((a, b) => a < b ? a : b);
            return {
              'class_name': e.key,
              'students': e.value.length,
              'complete': scores.length,
              'average': avg,
              'highest': highest,
              'lowest': lowest,
            };
          }).toList()..sort(
            (a, b) => '${a['class_name']}'.compareTo('${b['class_name']}'),
          );
      if (!mounted) return;
      setState(() {
        _classes = classes;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Classes (summary)'),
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
    if (_classes.isEmpty) {
      return const Center(child: Text('No scores found for this term.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _classes.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        final c = _classes[i];
        return ListTile(
          title: Text('${c['class_name']}'),
          subtitle: Text(
            '${c['students']} students · ${c['complete']} with full-term average\n'
            'Highest ${_fmt(c['highest'] as num?)} · Lowest ${_fmt(c['lowest'] as num?)}',
          ),
          isThreeLine: true,
          trailing: Text('Avg ${_fmt(c['average'] as num?)}'),
        );
      },
    );
  }
}
