import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'welcome_screen.dart';

const String _termsVersion = 'v1';

const List<String> _termsSections = [
  'Who owns the data: The school owns the student, staff and result data it enters. CornerStreams provides the system and keeps the data safe.',
  'Consent: The school is responsible for getting consent from parents or guardians for student information, as the Nigeria Data Protection Act 2023 requires.',
  'Use of data: CornerStreams uses the data only to run this school results system for the school.',
  'Keeping records: Records are kept for no more than one year and are then deleted. The school will be warned before any deletion.',
  'Scores: Only the teacher assigned to a subject can enter its scores. Every score change is recorded. The school cannot alter CA records once they are submitted.',
  'Logins: The admin keeps the admin password private. Teacher IDs and login codes are for that teacher only and must not be shared.',
  'Government rules: The school will follow the National Learner Identity Number (NLIN) and continuous assessment rules set by the government, as they are updated.',
  'Changes: CornerStreams may update these terms. The school will be asked to accept any new version.',
  'Law: These terms are governed by the laws of the Federal Republic of Nigeria.',
];

class FinishSetupScreen extends StatefulWidget {
  const FinishSetupScreen({super.key});

  @override
  State<FinishSetupScreen> createState() => _FinishSetupScreenState();
}

class _FinishSetupScreenState extends State<FinishSetupScreen> {
  String? _schoolId;
  Map<String, bool> _required = {};
  bool _agreed = false;
  bool _busy = false;
  bool _alreadyFinished = false;
  String? _finishedOn;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _allRequiredDone => _required.values.every((v) => v);

  bool get _canFinish =>
      _schoolId != null &&
      _required.isNotEmpty &&
      _allRequiredDone &&
      _agreed &&
      !_busy &&
      !_alreadyFinished;

  String _formatDate(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.day}/${d.month}/${d.year}';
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
      final bands = await client
          .from('grade_bands')
          .select('id')
          .eq('school_id', schoolId)
          .limit(1);

      if (!mounted) return;
      final finishedAt = school['setup_completed_at'] as String?;
      setState(() {
        _schoolId = schoolId;
        _alreadyFinished = finishedAt != null;
        _finishedOn = finishedAt == null ? null : _formatDate(finishedAt);
        _required = {
          'Classes': classes.isNotEmpty,
          'Subjects': subjects.isNotEmpty,
          'Students': students.isNotEmpty,
          'Staff': staff.isNotEmpty,
          'Assignments': assignments.isNotEmpty,
          'Grade bands': bands.isNotEmpty,
        };
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load your setup: $e');
    }
  }

  Future<void> _confirmFinish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish setup?'),
        content: const Text(
          'Check that the classes, subjects, students, staff, assignments and grade bands are right first. You can still edit steps from Home.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    if (ok == true) await _finish();
  }

  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final updated = await Supabase.instance.client
          .from('schools')
          .update({
            'setup_completed_at': now,
            'terms_version': _termsVersion,
            'terms_accepted_at': now,
          })
          .eq('id', _schoolId!)
          .select('id');
      if (updated.isEmpty) {
        throw 'Could not finish setup. Check that you are signed in as the admin.';
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not finish setup: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _lockMessage() {
    if (!_allRequiredDone) {
      return 'Finish the missing required steps from Home first.';
    }
    if (!_agreed) {
      return 'Tick the box to agree to the terms, then press Finish setup.';
    }
    return '';
  }

  Widget _panel({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Brand.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _panelHeader(
    IconData icon,
    Color colour,
    Color background,
    String title,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colour),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Brand.navy,
            ),
          ),
        ),
      ],
    );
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

  Widget _infoBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.softBlue,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 14, color: Brand.navy),
      ),
    );
  }

  Widget _messageBox(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 14, color: Colors.red.shade700),
      ),
    );
  }

  Widget _stepRow(String title, bool done, int index) {
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Brand.line),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: shape,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.checklist_rounded, color: colour),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Brand.navy,
                  ),
                ),
              ),
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: done ? Brand.green : Brand.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _termsSection(String section) {
    final split = section.indexOf(': ');
    final heading = split == -1 ? '' : section.substring(0, split);
    final body = split == -1 ? section : section.substring(split + 2);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (heading.isNotEmpty)
            Text(
              heading,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Brand.navy,
              ),
            ),
          if (heading.isNotEmpty) const SizedBox(height: 2),
          Text(
            body,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: Brand.muted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _introPanel() {
    return _panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelHeader(
            Icons.flag_rounded,
            Brand.green,
            Brand.softGreen,
            'Almost there',
          ),
          const SizedBox(height: 12),
          const Text(
            'Finish the required steps, read the terms, tick the box to agree, then press Finish setup.',
            style: TextStyle(fontSize: 14, color: Brand.muted),
          ),
        ],
      ),
    );
  }

  Widget _finishedPanel() {
    return _panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panelHeader(
            Icons.verified_rounded,
            Brand.green,
            Brand.softGreen,
            'Setup finished',
          ),
          const SizedBox(height: 12),
          Text(
            _finishedOn == null || _finishedOn!.isEmpty
                ? 'Report comments are open.'
                : 'Finished on $_finishedOn. Terms $_termsVersion accepted. Report comments are open.',
            style: const TextStyle(fontSize: 14, color: Brand.muted),
          ),
          const SizedBox(height: 20),
          PressScale(
            child: FilledButton.icon(
              onPressed: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                (route) => false,
              ),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Back to Home'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = _required.values.where((v) => v).length;
    final lock = _lockMessage();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            CsLogo(height: 28),
            SizedBox(width: 10),
            Text('Finish setup'),
          ],
        ),
        actions: [signOutButton(context)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              _alreadyFinished ? _finishedPanel() : _introPanel(),
              const SizedBox(height: 24),
              _sectionTitle(
                'Required steps ($doneCount of ${_required.length})',
              ),
              for (var i = 0; i < _required.length; i++)
                _stepRow(
                  _required.keys.elementAt(i),
                  _required.values.elementAt(i),
                  i,
                ),
              const SizedBox(height: 24),
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      Icons.gavel_rounded,
                      Brand.blue,
                      Brand.softBlue,
                      'Terms (version $_termsVersion)',
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 260,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Brand.wash,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Brand.line),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final section in _termsSections)
                              _termsSection(section),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (!_alreadyFinished) ...[
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Brand.line),
                  ),
                  child: CheckboxListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    activeColor: Brand.green,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _agreed,
                    onChanged: (_busy)
                        ? null
                        : (v) => setState(() => _agreed = v ?? false),
                    title: const Text(
                      'I have read the terms and I agree to them',
                      style: TextStyle(fontSize: 14, color: Brand.navy),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                PressScale(
                  child: FilledButton.icon(
                    onPressed: _canFinish ? _confirmFinish : null,
                    icon: const Icon(Icons.flag_rounded),
                    label: const Text('Finish setup'),
                  ),
                ),
                if (lock.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _infoBox(lock),
                ],
              ],
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_error != null) _messageBox(_error!),
            ],
          ),
        ),
      ),
    );
  }
}
