import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/home_screen.dart';
import '../theme/app_theme.dart';

class _Step {
  final String label;
  final bool done;
  const _Step(this.label, this.done);
}

class SetupStatusBanner extends StatefulWidget {
  const SetupStatusBanner({super.key});

  @override
  State<SetupStatusBanner> createState() => _SetupStatusBannerState();
}

class _SetupStatusBannerState extends State<SetupStatusBanner> {
  bool _loading = true;
  bool _finished = true;
  List<_Step> _steps = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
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

      final school = await client
          .from('schools')
          .select('setup_completed_at')
          .eq('id', schoolId)
          .single();
      final classes =
          await client.from('classes').select('id').eq('school_id', schoolId)
              as List;
      final subjects =
          await client
                  .from('subjects')
                  .select('id, class_id')
                  .eq('school_id', schoolId)
              as List;
      final staff =
          await client
                  .from('school_members')
                  .select('user_id')
                  .eq('school_id', schoolId)
                  .not('staff_id', 'is', null)
              as List;
      final assignments =
          await client
                  .from('subject_assignments')
                  .select('subject_id, teacher_id')
                  .eq('school_id', schoolId)
              as List;
      final students =
          await client
                  .from('students')
                  .select('class_id')
                  .eq('school_id', schoolId)
              as List;
      final bands =
          await client
                  .from('grade_bands')
                  .select('level')
                  .eq('school_id', schoolId)
                  .eq('scale', 'full')
              as List;

      final classIds = {for (final c in classes) '${(c as Map)['id']}'};
      final subjectIds = {for (final s in subjects) '${(s as Map)['id']}'};
      final classesWithSubjects = {
        for (final s in subjects) '${(s as Map)['class_id']}',
      };
      final classesWithStudents = {
        for (final s in students) '${(s as Map)['class_id']}',
      };
      final assignedSubjects = {
        for (final a in assignments)
          if ((a as Map)['teacher_id'] != null) '${a['subject_id']}',
      };
      final levels = {for (final b in bands) '${(b as Map)['level']}'};

      if (!mounted) return;
      setState(() {
        _finished = school['setup_completed_at'] != null;
        _steps = [
          _Step('Classes', classIds.isNotEmpty),
          _Step(
            'Subjects in every class',
            classIds.isNotEmpty && classIds.every(classesWithSubjects.contains),
          ),
          _Step('Staff', staff.isNotEmpty),
          _Step(
            'A teacher for every subject',
            subjectIds.isNotEmpty &&
                subjectIds.every(assignedSubjects.contains),
          ),
          _Step(
            'Students in every class',
            classIds.isNotEmpty && classIds.every(classesWithStudents.contains),
          ),
          _Step(
            'Grade bands (primary, JSS and SSS)',
            levels.containsAll(['primary', 'jss', 'sss']),
          ),
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _openSetup() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _finished) return const SizedBox.shrink();

    final missing = _steps.where((s) => !s.done).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Brand.softBlue,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Brand.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              missing == 0
                  ? 'Your school setup is almost done'
                  : 'Your school setup is not finished',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Brand.navy,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              missing == 0
                  ? 'Press Finish setup to complete it.'
                  : '$missing step${missing == 1 ? '' : 's'} still to do.',
              style: const TextStyle(fontSize: 13, color: Brand.muted),
            ),
            const SizedBox(height: 12),
            for (final s in _steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(
                      s.done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 20,
                      color: s.done ? Brand.green : Brand.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.label,
                        style: const TextStyle(fontSize: 14, color: Brand.navy),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _openSetup,
              child: const Text('Finish setup'),
            ),
          ],
        ),
      ),
    );
  }
}
