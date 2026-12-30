import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/subject_template.dart';
import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'students_screen.dart';
import 'suggested_subjects_screen.dart';

const _navy = Color(0xFF0B2A4F);
const Map<String, String> _levelNames = {
  'primary': 'Primary School Education',
  'jss': 'Junior Secondary (JSS)',
  'sss': 'Senior Secondary (SSS)',
};

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  final _name = TextEditingController();
  final _objective = TextEditingController(text: '40');
  final _theory = TextEditingController(text: '20');
  final _practical = TextEditingController(text: '20');
  String? _schoolId;
  String? _classId;
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _subjects = [];
  bool _busy = false;
  String? _error;
  String? _notice;
  List<String> _uploadErrors = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _objective.dispose();
    _theory.dispose();
    _practical.dispose();
    super.dispose();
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
      final classRows = await client
          .from('classes')
          .select('id, name, level')
          .eq('school_id', schoolId)
          .order('name');
      final classes = List<Map<String, dynamic>>.from(classRows);
      final keep = classes.any((c) => c['id'] == _classId);
      final classId = keep
          ? _classId
          : (classes.isNotEmpty ? classes.first['id'] as String : null);
      if (!mounted) return;
      setState(() {
        _schoolId = schoolId;
        _classes = classes;
        _classId = classId;
      });
      await _loadSubjects();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load classes: $e');
    }
  }

  Future<void> _loadSubjects() async {
    if (_schoolId == null || _classId == null) {
      if (mounted) setState(() => _subjects = []);
      return;
    }
    try {
      final rows = await Supabase.instance.client
          .from('subjects')
          .select('id, name, exam_objective, exam_theory, exam_practical')
          .eq('school_id', _schoolId!)
          .eq('class_id', _classId!)
          .order('name');
      if (!mounted) return;
      setState(() => _subjects = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load subjects: $e');
    }
  }

  /// The level (primary, jss or sss) of the class chosen in the dropdown.
  String? _selectedLevel() {
    for (final c in _classes) {
      if (c['id'] == _classId) return (c['level'] as String?) ?? 'primary';
    }
    return null;
  }

  Future<void> _addSubject() async {
    final name = _name.text.trim();
    final o = int.tryParse(_objective.text) ?? -1;
    final t = int.tryParse(_theory.text) ?? -1;
    final p = int.tryParse(_practical.text) ?? -1;
    if (_classId == null || _schoolId == null) {
      setState(() => _error = 'Add a class first, then choose it here.');
      return;
    }
    if (name.isEmpty) {
      setState(() => _error = 'Type a subject name first.');
      return;
    }
    if (o < 0 || t < 0 || p < 0 || o + t + p != 80) {
      setState(
        () => _error = 'Objective, theory and practical must add up to 80.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.from('subjects').insert({
        'school_id': _schoolId,
        'class_id': _classId,
        'name': name,
        'exam_objective': o,
        'exam_theory': t,
        'exam_practical': p,
      });
      _name.clear();
      await _loadSubjects();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not add subject: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSubject(String id) async {
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.from('subjects').delete().eq('id', id);
      await _loadSubjects();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not delete subject: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Opens a box to change one subject's split. The server checks it again,
  /// including the score lock.
  Future<void> _editSplit(Map<String, dynamic> s) async {
    final o = TextEditingController(text: '${s['exam_objective']}');
    final t = TextEditingController(text: '${s['exam_theory']}');
    final p = TextEditingController(text: '${s['exam_practical']}');
    String? message;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: Text('Edit ${s['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: o,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Objective'),
              ),
              TextField(
                controller: t,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Theory'),
              ),
              TextField(
                controller: p,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Practical'),
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    message!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final oi = int.tryParse(o.text) ?? -1;
                final ti = int.tryParse(t.text) ?? -1;
                final pi = int.tryParse(p.text) ?? -1;
                if (oi < 0 || ti < 0 || pi < 0 || oi + ti + pi != 80) {
                  setDialog(
                    () => message =
                        'Objective, theory and practical must add up to 80.',
                  );
                  return;
                }
                try {
                  await Supabase.instance.client.rpc(
                    'apply_subject_splits',
                    params: {
                      'p_school_id': _schoolId,
                      'p_rows': [
                        {
                          'subject_id': s['id'],
                          'objective': oi,
                          'theory': ti,
                          'practical': pi,
                        },
                      ],
                      'p_complete': false,
                    },
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } on PostgrestException catch (e) {
                  setDialog(() => message = e.message);
                } catch (e) {
                  setDialog(() => message = 'Could not save: $e');
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    o.dispose();
    t.dispose();
    p.dispose();

    if (saved == true) {
      if (mounted) setState(() => _notice = 'Split updated for ${s['name']}.');
      await _loadSubjects();
    }
  }

  /// Builds the class list the template needs: saved subjects, with ids and splits.
  Future<List<TemplateClass>> _templateClasses() async {
    final rows = await Supabase.instance.client
        .from('subjects')
        .select(
          'id, name, class_id, exam_objective, exam_theory, exam_practical',
        )
        .eq('school_id', _schoolId!)
        .order('name');
    final saved = <String, List<TemplateSubject>>{};
    for (final r in rows) {
      final cid = r['class_id'] as String?;
      if (cid == null) continue;
      saved
          .putIfAbsent(cid, () => <TemplateSubject>[])
          .add(
            TemplateSubject(
              id: r['id'] as String,
              name: (r['name'] as String).trim(),
              objective: (r['exam_objective'] as num).toInt(),
              theory: (r['exam_theory'] as num).toInt(),
              practical: (r['exam_practical'] as num).toInt(),
            ),
          );
    }
    return [
      for (final c in _classes)
        TemplateClass(
          id: c['id'] as String,
          name: c['name'] as String,
          level: (c['level'] as String?) ?? 'primary',
          subjects: saved[c['id']] ?? const <TemplateSubject>[],
        ),
    ];
  }

  /// Downloads a template with one sheet per class, only for the selected level.
  Future<void> _downloadTemplate() async {
    final level = _selectedLevel();
    if (level == null || _schoolId == null) {
      setState(
        () => _error = 'Choose a class first, then download the template.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _uploadErrors = [];
    });
    try {
      final all = await _templateClasses();
      final levelClasses = all.where((c) => c.level == level).toList();
      if (levelClasses.isEmpty) {
        if (mounted) {
          setState(() => _error = 'No classes exist for this level yet.');
        }
        return;
      }
      final bytes = buildSubjectTemplate(levelClasses);
      await FileSaver.instance.saveFile(
        name: 'subject_template_$level',
        bytes: bytes,
        fileExtension: 'xlsx',
        mimeType: MimeType.other,
      );
      if (mounted) {
        setState(
          () => _notice =
              'Template downloaded with ${levelClasses.length} class sheet(s).',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not download the template: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Uploads the filled template. Checked in the app, then checked again on the
  /// server, which saves all rows or none.
  Future<void> _uploadTemplate() async {
    if (_classes.isEmpty || _schoolId == null) {
      setState(() => _error = 'Add a class first, then upload the template.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
      _uploadErrors = [];
    });
    try {
      final file = await FilePicker.pickFile();
      if (file == null) return;
      if (!file.name.toLowerCase().endsWith('.xlsx')) {
        if (mounted) setState(() => _error = 'Upload an .xlsx file.');
        return;
      }
      final bytes = await file.readAsBytes();
      final classes = await _templateClasses();
      final result = readSubjectTemplate(bytes, classes);

      if (result.errors.isNotEmpty) {
        if (mounted) {
          setState(() {
            _uploadErrors = result.errors;
            _error = 'Nothing was saved. Fix these rows and upload again.';
          });
        }
        return;
      }
      if (result.rows.isEmpty) {
        if (mounted) {
          setState(() => _error = 'No subjects were found in the file.');
        }
        return;
      }

      final updated = await Supabase.instance.client.rpc(
        'apply_subject_splits',
        params: {
          'p_school_id': _schoolId,
          'p_rows': [
            for (final r in result.rows)
              {
                'subject_id': r.subjectId,
                'objective': r.objective,
                'theory': r.theory,
                'practical': r.practical,
              },
          ],
        },
      );
      await _loadSubjects();
      if (mounted) {
        setState(() => _notice = 'Updated $updated subjects from the file.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = 'Nothing was saved. $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StudentsScreen()),
    );
  }

  String _classLabel(Map<String, dynamic> c) {
    final level = _levelNames[c['level']] ?? 'No level set';
    return '${c['name']} · $level';
  }

  Widget _examField(String label, TextEditingController controller) {
    return Expanded(
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
      ),
    );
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
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Brand.navy,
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

  Widget _messageBox(String text, {required bool success}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: success ? Brand.softGreen : const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          color: success ? Brand.green : Colors.red.shade700,
        ),
      ),
    );
  }

  Widget _actionCard({
    required IconData icon,
    required Color colour,
    required Color background,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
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
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Brand.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _subjectCard(Map<String, dynamic> s, int index) {
    final name = (s['name'] as String?) ?? '';
    return Card(
      child: ListTile(
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.w700, color: _navy),
        ),
        subtitle: Text(
          'Objective ${s['exam_objective']} · Theory ${s['exam_theory']} · Practical ${s['exam_practical']}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy ? null : () => _editSplit(s),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : () => _deleteSubject(s['id'] as String),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final level = _selectedLevel();
    final downloadLabel = level == null
        ? 'Download template'
        : 'Download template for ${_levelNames[level] ?? 'this level'}';

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [CsLogo(height: 28), SizedBox(width: 10), Text('Subjects')],
        ),
        actions: [signOutButton(context)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      Icons.menu_book_rounded,
                      Brand.green,
                      Brand.softGreen,
                      'Add a subject',
                    ),
                    const SizedBox(height: 20),
                    if (_classes.isEmpty)
                      _infoBox('No classes yet. Go back and add a class first.')
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _classId,
                        decoration: const InputDecoration(
                          labelText: 'Class',
                          prefixIcon: Icon(
                            Icons.meeting_room_rounded,
                            color: Brand.blue,
                          ),
                        ),
                        items: [
                          for (final c in _classes)
                            DropdownMenuItem(
                              value: c['id'] as String,
                              child: Text(_classLabel(c)),
                            ),
                        ],
                        onChanged: (value) {
                          setState(() => _classId = value);
                          _loadSubjects();
                        },
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Subject name, e.g. Mathematics',
                        prefixIcon: Icon(
                          Icons.edit_rounded,
                          color: Brand.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Exam split (must add up to 80, use 0 if there is no practical)',
                      style: TextStyle(fontSize: 13, color: Brand.muted),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _examField('Objective', _objective),
                        const SizedBox(width: 8),
                        _examField('Theory', _theory),
                        const SizedBox(width: 8),
                        _examField('Practical', _practical),
                      ],
                    ),
                    const SizedBox(height: 20),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _addSubject,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add subject'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _sectionTitle('Quick options'),
              _actionCard(
                icon: Icons.lightbulb_rounded,
                colour: Brand.lime,
                background: Brand.softGreen,
                title: 'Choose from suggested subjects',
                subtitle: 'Pick from the standard list',
                onTap: _classId == null
                    ? null
                    : () async {
                        final cls = _classes.firstWhere(
                          (c) => c['id'] == _classId,
                        );
                        final added = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SuggestedSubjectsScreen(
                              schoolId: _schoolId!,
                              classId: _classId!,
                              level: (cls['level'] as String?) ?? 'primary',
                              className: cls['name'] as String,
                            ),
                          ),
                        );
                        if (added == true) _loadSubjects();
                      },
              ),
              const SizedBox(height: 10),
              _actionCard(
                icon: Icons.file_download_rounded,
                colour: Brand.blue,
                background: Brand.softBlue,
                title: downloadLabel,
                subtitle: 'Get the Excel template',
                onTap: _busy || level == null ? null : _downloadTemplate,
              ),
              const SizedBox(height: 10),
              _actionCard(
                icon: Icons.file_upload_rounded,
                colour: Brand.green,
                background: Brand.softGreen,
                title: 'Upload filled template',
                subtitle: 'Save the split changes',
                onTap: _busy ? null : _uploadTemplate,
              ),
              const SizedBox(height: 24),
              _sectionTitle('Subjects in this class (${_subjects.length})'),
              if (_classId != null && _subjects.isEmpty)
                _infoBox('No subjects for this class yet.'),
              for (var i = 0; i < _subjects.length; i++)
                _subjectCard(_subjects[i], i),
              const SizedBox(height: 24),
              PressScale(
                child: OutlinedButton.icon(
                  onPressed: _continue,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continue'),
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (_notice != null) _messageBox(_notice!, success: true),
              if (_error != null) _messageBox(_error!, success: false),
              for (final e in _uploadErrors)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(e, style: const TextStyle(color: Colors.red)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
