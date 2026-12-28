import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/nerdc_subjects.dart';

class SuggestedSubjectsScreen extends StatefulWidget {
  final String schoolId;
  final String classId;
  final String level;
  final String className;

  const SuggestedSubjectsScreen({
    super.key,
    required this.schoolId,
    required this.classId,
    required this.level,
    required this.className,
  });

  @override
  State<SuggestedSubjectsScreen> createState() =>
      _SuggestedSubjectsScreenState();
}

class _SuggestedSubjectsScreenState extends State<SuggestedSubjectsScreen> {
  late Map<String, List<String>> _groups;
  final Set<String> _selected = {};
  final Set<String> _alreadyAdded = {};
  final _custom = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _groups = {
      for (final e in _groupsForLevel(widget.level).entries)
        e.key: List<String>.from(e.value),
    };
    _loadExisting();
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Map<String, List<String>> _groupsForLevel(String level) {
    if (level == 'primary') {
      // Primary School Education = Primary 1 to 3 plus Primary 4 to 6, no repeats.
      final merged = <String, List<String>>{};
      for (final source in [
        nerdcSubjectGroups['primary_1_3']!,
        nerdcSubjectGroups['primary_4_6']!,
      ]) {
        for (final entry in source.entries) {
          final list = merged.putIfAbsent(entry.key, () => <String>[]);
          for (final subject in entry.value) {
            if (!list.contains(subject)) list.add(subject);
          }
        }
      }
      return merged;
    }
    return nerdcSubjectGroups[level] ?? {};
  }

  Future<void> _loadExisting() async {
    try {
      final rows = await Supabase.instance.client
          .from('subjects')
          .select('name')
          .eq('class_id', widget.classId);
      if (!mounted) return;
      setState(() {
        _alreadyAdded
          ..clear()
          ..addAll(rows.map((r) => r['name'] as String));
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load subjects: $e');
    }
  }

  void _toggle(String group, String subject, bool? value) {
    setState(() {
      if (value == true) {
        // Groups marked "(choose one)" allow only one pick.
        if (group.contains('(choose one)')) {
          for (final s in _groups[group]!) {
            _selected.remove(s);
          }
        }
        _selected.add(subject);
      } else {
        _selected.remove(subject);
      }
    });
  }

  void _addCustom() {
    final name = _custom.text.trim();
    if (name.isEmpty) return;
    final exists = _groups.values.any((list) => list.contains(name));
    if (exists) {
      setState(() => _error = 'That subject is already in the list.');
      return;
    }
    setState(() {
      _groups.putIfAbsent('Added by school', () => []).add(name);
      _selected.add(name);
      _custom.clear();
      _error = null;
    });
  }

  Future<void> _save() async {
    final rows = [
      for (final name in _selected)
        if (!_alreadyAdded.contains(name))
          {
            'school_id': widget.schoolId,
            'class_id': widget.classId,
            'name': name,
            'exam_objective': 40,
            'exam_theory': 40,
            'exam_practical': 0,
          },
    ];
    if (rows.isEmpty) {
      setState(() => _error = 'Tick at least one subject.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.from('subjects').insert(rows);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save subjects: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Subjects for ${widget.className}')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Tick the subjects this class uses. Each one starts with a 40 / 40 / 0 split. You can change it later.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _custom,
                decoration: const InputDecoration(
                  labelText: 'Add a subject not on the list',
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _addCustom,
                child: const Text('Add to list'),
              ),
              const SizedBox(height: 16),
              for (final group in _groups.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 4),
                  child: Text(
                    group.key,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                for (final subject in group.value)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(subject),
                    subtitle: _alreadyAdded.contains(subject)
                        ? const Text('Already added to this class')
                        : null,
                    value:
                        _alreadyAdded.contains(subject) ||
                        _selected.contains(subject),
                    onChanged: _alreadyAdded.contains(subject)
                        ? null
                        : (v) => _toggle(group.key, subject, v),
                  ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Add selected subjects'),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
