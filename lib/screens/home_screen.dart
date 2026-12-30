import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'assignments_screen.dart';
import 'classes_screen.dart';
import 'comment_bank_screen.dart';
import 'finish_setup_screen.dart';
import 'grade_bands_screen.dart';
import 'school_profile_screen.dart';
import 'staff_screen.dart';
import 'students_screen.dart';
import 'subjects_screen.dart';
import 'setup_templates_screen.dart';
import '../teacher_score_screen.dart';
import '../principal_review_screen.dart';
import '../vetting_screen.dart';
import '../admin_term_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _SetupStep {
  const _SetupStep({
    required this.title,
    required this.note,
    required this.done,
    this.isRequired = false,
    this.screen,
  });

  final String title;
  final String note;
  final bool done;
  final bool isRequired;
  final Widget? screen; // null means the screen is not built yet
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  bool _isAdmin = false;
  bool _setupDone = false;
  String? _error;
  List<_SetupStep> _steps = [];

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
      final userId = client.auth.currentUser!.id;
      final membership = await client
          .from('school_members')
          .select('school_id, role')
          .eq('user_id', userId)
          .limit(1)
          .single();
      final schoolId = membership['school_id'] as String;
      final role = membership['role'] as String;

      if (role != 'admin') {
        if (!mounted) return;
        setState(() {
          _isAdmin = false;
          _loading = false;
        });
        return;
      }

      final school = await client
          .from('schools')
          .select('primary_color, setup_completed_at')
          .eq('id', schoolId)
          .single();
      final classes = await client
          .from('classes')
          .select('id')
          .eq('school_id', schoolId)
          .limit(1);
      final subjects = await client
          .from('subjects')
          .select('id')
          .eq('school_id', schoolId)
          .limit(1);
      final students = await client
          .from('students')
          .select('id')
          .eq('school_id', schoolId)
          .limit(1);
      final staff = await client
          .from('school_members')
          .select('user_id')
          .eq('school_id', schoolId)
          .not('staff_id', 'is', null)
          .limit(1);
      final assignments = await client
          .from('subject_assignments')
          .select('subject_id')
          .eq('school_id', schoolId)
          .limit(1);
      final bandRows = await client
          .from('grade_bands')
          .select('level')
          .eq('school_id', schoolId);
      final bandLevels = {for (final r in bandRows) r['level'] as String};
      final bandsReady = const [
        'primary',
        'jss',
        'sss',
      ].every(bandLevels.contains);

      if (!mounted) return;
      setState(() {
        _isAdmin = true;
        _loading = false;
        _setupDone = school['setup_completed_at'] != null;
        _steps = [
          _SetupStep(
            title: 'School profile',
            note: 'Optional',
            done: school['primary_color'] != null,
            screen: SchoolProfileScreen(),
          ),
          _SetupStep(
            title: 'Classes',
            note: 'Required',
            isRequired: true,
            done: classes.isNotEmpty,
            screen: ClassesScreen(),
          ),
          _SetupStep(
            title: 'Subjects',
            note: 'Required',
            isRequired: true,
            done: subjects.isNotEmpty,
            screen: SubjectsScreen(),
          ),
          _SetupStep(
            title: 'Students',
            note: 'Required',
            isRequired: true,
            done: students.isNotEmpty,
            screen: StudentsScreen(),
          ),
          _SetupStep(
            title: 'Staff',
            note: 'Required',
            isRequired: true,
            done: staff.isNotEmpty,
            screen: StaffScreen(),
          ),
          _SetupStep(
            title: 'Assignments',
            note: 'Required',
            isRequired: true,
            done: assignments.isNotEmpty,
            screen: AssignmentsScreen(),
          ),
          _SetupStep(
            title: 'Grade bands',
            note: 'Required',
            isRequired: true,
            done: bandsReady,
            screen: GradeBandsScreen(),
          ),
        ];
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Could not load your setup: $e';
        });
      }
    }
  }

  Future<void> _open(_SetupStep step) async {
    if (step.screen == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${step.title} is not built yet.')),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => step.screen!),
    );
    if (mounted) _load();
  }

  Future<void> _openReport(String report) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CommentBankScreen(report: report)),
    );
    if (mounted) _load();
  }

  IconData _iconFor(String title) {
    switch (title) {
      case 'School profile':
        return Icons.palette_rounded;
      case 'Classes':
        return Icons.meeting_room_rounded;
      case 'Subjects':
        return Icons.menu_book_rounded;
      case 'Students':
        return Icons.groups_rounded;
      case 'Staff':
        return Icons.badge_rounded;
      case 'Assignments':
        return Icons.assignment_ind_rounded;
      case 'Grade bands':
        return Icons.bar_chart_rounded;
      case 'Finish setup':
        return Icons.flag_rounded;
      default:
        return Icons.settings_rounded;
    }
  }

  List<_SetupStep> _allSteps() {
    final requiredReady = _steps
        .where((s) => s.isRequired)
        .every((s) => s.done);
    return [
      ..._steps,
      _SetupStep(
        title: 'Finish setup',
        note: _setupDone
            ? 'Completed'
            : requiredReady
            ? 'Ready to finish'
            : 'Unlocks when the required steps are ticked',
        done: _setupDone,
        screen: FinishSetupScreen(),
      ),
    ];
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Brand.navy,
        ),
      ),
    );
  }

  Widget _grid(List<Widget> children) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 2.7,
      children: children,
    );
  }

  Widget _tile({
    required VoidCallback onTap,
    required IconData icon,
    required Color colour,
    required Color background,
    required String title,
    required String note,
    required Widget badge,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Brand.line),
    );
    return PressScale(
      child: Material(
        color: Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: colour, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconTheme(data: const IconThemeData(size: 20), child: badge),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepTile(_SetupStep step, int index) {
    final useBlue = index.isEven;
    return _tile(
      onTap: () => _open(step),
      icon: _iconFor(step.title),
      colour: useBlue ? Brand.blue : Brand.green,
      background: useBlue ? Brand.softBlue : Brand.softGreen,
      title: step.title,
      note: step.note,
      badge: Icon(
        step.done
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded,
        color: step.done ? (useBlue ? Brand.blue : Brand.green) : Brand.muted,
      ),
    );
  }

  Widget _reportTile({
    required String title,
    required String report,
    required IconData icon,
    required Color colour,
    required Color background,
  }) {
    return _tile(
      onTap: () => _openReport(report),
      icon: icon,
      colour: colour,
      background: background,
      title: title,
      note: 'Comments for this report',
      badge: const Icon(Icons.chevron_right_rounded, color: Brand.muted),
    );
  }

  Widget _progressCard(int done, int total) {
    final value = total == 0 ? 0.0 : done / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Brand.softBlue, Colors.white],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Brand.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Setup progress',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Brand.navy,
                  ),
                ),
              ),
              Text(
                '$done of $total done',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Brand.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 12,
              child: Stack(
                children: [
                  Container(color: Brand.line),
                  FractionallySizedBox(
                    widthFactor: value,
                    heightFactor: 1,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Brand.blue, Brand.green],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _adminItems() {
    final steps = _allSteps();
    final doneCount = steps.where((s) => s.done).length;

    return [
      _sectionTitle('Reports'),
      _grid([
        _reportTile(
          title: 'Half term',
          report: 'half_term',
          icon: Icons.description_rounded,
          colour: Brand.blue,
          background: Brand.softBlue,
        ),
        _reportTile(
          title: 'Full term',
          report: 'full_term',
          icon: Icons.summarize_rounded,
          colour: Brand.green,
          background: Brand.softGreen,
        ),
      ]),
      const SizedBox(height: 16),
      PressScale(
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const PrincipalReviewScreen()),
          ),
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('Report reviews and publish'),
        ),
      ),
      const SizedBox(height: 24),
      PressScale(
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminTermScreen()),
          ),
          icon: const Icon(Icons.event_note_rounded),
          label: const Text('Terms and reports'),
        ),
      ),
      const SizedBox(height: 12),
      PressScale(
        child: OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SetupTemplatesScreen()),
          ),
          icon: const Icon(Icons.file_download_rounded),
          label: const Text('Setup templates (Excel)'),
        ),
      ),
      const SizedBox(height: 12),
      _sectionTitle('School setup'),
      _progressCard(doneCount, steps.length),
      const SizedBox(height: 12),
      _grid([for (var i = 0; i < steps.length; i++) _stepTile(steps[i], i)]),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? 'unknown';
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [CsLogo(height: 28), SizedBox(width: 10), Text('Home')],
        ),
        actions: [signOutButton(context)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    const Text(
                      'Welcome back',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Brand.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Signed in as $email',
                      style: const TextStyle(fontSize: 14, color: Brand.muted),
                    ),
                    const SizedBox(height: 20),
                    if (_error != null)
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    if (_isAdmin) ..._adminItems(),
                    if (!_isAdmin && _error == null) ...[
                      PressScale(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TeacherScoreScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.edit_rounded),
                          label: const Text('Enter scores'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PressScale(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PrincipalReviewScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.fact_check_outlined),
                          label: const Text('Report reviews'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      PressScale(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const VettingScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.rule_rounded),
                          label: const Text('Reports to vet'),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
