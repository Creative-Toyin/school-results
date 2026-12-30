import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'subjects_screen.dart';

const Map<String, String> levelLabels = {
  'primary': 'Primary School Education',
  'jss': 'Junior Secondary (JSS)',
  'sss': 'Senior Secondary (SSS)',
};

class ClassesScreen extends StatefulWidget {
  const ClassesScreen({super.key});

  @override
  State<ClassesScreen> createState() => _ClassesScreenState();
}

class _ClassesScreenState extends State<ClassesScreen> {
  final _name = TextEditingController();
  String _level = 'primary';
  String? _schoolId;
  List<Map<String, dynamic>> _classes = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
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
      final rows = await client
          .from('classes')
          .select('id, name, level')
          .eq('school_id', schoolId)
          .order('name');
      if (!mounted) return;
      setState(() {
        _schoolId = schoolId;
        _classes = List<Map<String, dynamic>>.from(rows);
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load classes: $e');
    }
  }

  Future<void> _addClass() async {
    final name = _name.text.trim();
    if (name.isEmpty || _schoolId == null) {
      setState(() => _error = 'Type a class name first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.from('classes').insert({
        'school_id': _schoolId,
        'name': name,
        'level': _level,
      });
      _name.clear();
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not add class: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteClass(String id) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.from('classes').delete().eq('id', id);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not delete class: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubjectsScreen()),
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

  Widget _classCard(Map<String, dynamic> c, int index) {
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Brand.line),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PressScale(
        child: Material(
          color: Colors.white,
          shape: shape,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.meeting_room_rounded, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${c['name']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Brand.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        levelLabels[c['level']] ?? 'No level set',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Brand.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: _busy
                      ? null
                      : () => _deleteClass(c['id'] as String),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFFDECEC),
                    foregroundColor: Colors.red.shade400,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [CsLogo(height: 28), SizedBox(width: 10), Text('Classes')],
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
                      Icons.meeting_room_rounded,
                      Brand.blue,
                      Brand.softBlue,
                      'Add a class',
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Class name, e.g. JSS 1 Paige',
                        prefixIcon: Icon(
                          Icons.meeting_room_rounded,
                          color: Brand.blue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _level,
                      decoration: const InputDecoration(
                        labelText: 'Level',
                        prefixIcon: Icon(
                          Icons.school_rounded,
                          color: Brand.green,
                        ),
                      ),
                      items: [
                        for (final entry in levelLabels.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _level = value);
                      },
                    ),
                    const SizedBox(height: 20),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _addClass,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add class'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _sectionTitle('Your classes (${_classes.length})'),
              if (_classes.isEmpty) _infoBox('No classes yet.'),
              for (var i = 0; i < _classes.length; i++)
                _classCard(_classes[i], i),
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
              if (_error != null) _messageBox(_error!),
            ],
          ),
        ),
      ),
    );
  }
}
