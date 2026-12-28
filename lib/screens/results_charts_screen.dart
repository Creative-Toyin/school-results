import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';

num? _n(dynamic v) => v == null ? null : num.tryParse('$v');

class ResultsChartsScreen extends StatefulWidget {
  const ResultsChartsScreen({super.key});

  @override
  State<ResultsChartsScreen> createState() => _ResultsChartsScreenState();
}

class _ResultsChartsScreenState extends State<ResultsChartsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _students = [];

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
      final rows = await client.rpc(
        'admin_results_rows',
        params: {'p_term': 'first'},
      );
      final students = await client.rpc(
        'admin_student_summary',
        params: {'p_term': 'first'},
      );
      if (!mounted) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(rows as List);
        _students = List<Map<String, dynamic>>.from(students as List);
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
      backgroundColor: Brand.wash,
      appBar: AppBar(
        title: const Text('Charts'),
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
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card('Subject averages (full term)', _subjectChart()),
        _card('Score spread (student averages)', _spreadChart()),
      ],
    );
  }

  Widget _card(String title, Widget chart) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Brand.navy,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(height: 240, child: chart),
        ],
      ),
    );
  }

  Widget _subjectChart() {
    final sums = <String, double>{};
    final counts = <String, int>{};
    for (final r in _rows) {
      if (r['other_ca'] == null || r['exam'] == null) continue;
      final name = '${r['subject_name']}';
      sums[name] =
          (sums[name] ?? 0.0) + (_n(r['full_term_total']) ?? 0).toDouble();
      counts[name] = (counts[name] ?? 0) + 1;
    }
    if (sums.isEmpty) {
      return const Center(child: Text('No full-term averages yet.'));
    }
    final names = sums.keys.toList()..sort();
    final values = [for (final n in names) sums[n]! / counts[n]!];
    return BarChart(
      BarChartData(
        maxY: 100,
        barGroups: [
          for (var i = 0; i < names.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(toY: values[i], color: Brand.navy, width: 18),
              ],
            ),
        ],
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= names.length) {
                  return const SizedBox.shrink();
                }
                final label = names[i];
                return Text(
                  label.length > 8 ? '${label.substring(0, 8)}…' : label,
                  style: const TextStyle(fontSize: 10),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _spreadChart() {
    final bins = List<int>.filled(10, 0);
    for (final s in _students) {
      final avg = _n(s['full_average']);
      if (avg == null) continue;
      final raw = (avg / 10).floor();
      final i = raw < 0 ? 0 : (raw > 9 ? 9 : raw);
      bins[i]++;
    }
    final top = bins.fold<int>(0, (m, v) => v > m ? v : m);
    return BarChart(
      BarChartData(
        maxY: (top + 1).toDouble(),
        barGroups: [
          for (var i = 0; i < bins.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: bins[i].toDouble(),
                  color: Brand.blue,
                  width: 14,
                ),
              ],
            ),
        ],
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) => Text(
                '${value.toInt() * 10}',
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
