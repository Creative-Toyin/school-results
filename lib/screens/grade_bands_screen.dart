import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import '../widgets/sign_out_button.dart';
import 'home_screen.dart';

const Map<String, String> _levelNames = {
  'primary': 'Primary School Education',
  'jss': 'Junior Secondary (JSS)',
  'sss': 'Senior Secondary (SSS)',
};

class GradeBandsScreen extends StatefulWidget {
  const GradeBandsScreen({super.key});

  @override
  State<GradeBandsScreen> createState() => _GradeBandsScreenState();
}

class _GradeBandsScreenState extends State<GradeBandsScreen> {
  final _code = TextEditingController();
  final _min = TextEditingController();
  final _remark = TextEditingController();
  String _level = 'primary';
  String _scale = 'full';
  String? _schoolId;
  String? _editingId;
  List<Map<String, dynamic>> _bands = [];
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    _min.dispose();
    _remark.dispose();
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
      if (!mounted) return;
      setState(() => _schoolId = membership['school_id'] as String);
      await _loadBands();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load grade bands: $e');
    }
  }

  Future<void> _loadBands() async {
    if (_schoolId == null) return;
    try {
      final rows = await Supabase.instance.client
          .from('grade_bands')
          .select('id, code, min_score, remark')
          .eq('school_id', _schoolId!)
          .eq('level', _level)
          .eq('scale', _scale)
          .order('min_score', ascending: false);
      if (!mounted) return;
      setState(() => _bands = List<Map<String, dynamic>>.from(rows));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load grade bands: $e');
    }
  }

  void _clearForm() {
    _code.clear();
    _min.clear();
    _remark.clear();
    if (mounted) setState(() => _editingId = null);
  }

  void _startEdit(Map<String, dynamic> b) {
    setState(() {
      _editingId = b['id'] as String;
      _error = null;
      _notice = null;
    });
    _code.text = '${b['code']}';
    _min.text = '${b['min_score']}';
    _remark.text = '${b['remark']}';
  }

  Future<void> _submitBand() async {
    final code = _code.text.trim();
    final min = int.tryParse(_min.text) ?? -1;
    final remark = _remark.text.trim();
    if (_schoolId == null) return;
    if (code.isEmpty || remark.isEmpty) {
      setState(
        () => _error = 'Fill in the grade, the minimum score and the remark.',
      );
      return;
    }
    final maxScore = _scale == 'half' ? 40 : 100;
    if (min < 0 || min > maxScore) {
      setState(() => _error = 'Minimum score must be between 0 and $maxScore.');
      return;
    }
    final editingId = _editingId;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final client = Supabase.instance.client;
      if (editingId == null) {
        await client.from('grade_bands').insert({
          'school_id': _schoolId,
          'level': _level,
          'scale': _scale,
          'code': code,
          'min_score': min,
          'remark': remark,
        });
      } else {
        await client
            .from('grade_bands')
            .update({'code': code, 'min_score': min, 'remark': remark})
            .eq('id', editingId);
      }
      _clearForm();
      await _loadBands();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save grade band: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyStandardScale() async {
    if (_scale == 'half') {
      setState(
        () => _notice = 'The standard scale is for the full term (/100). Add half-term bands by hand.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final added =
          (await Supabase.instance.client.rpc(
            'admin_apply_default_grade_bands',
            params: {'p_level': _level},
          ) as int?) ??
          0;
      await _loadBands();
      if (mounted) {
        setState(() {
          _notice = added == 0
              ? 'The standard scale is already in place for this level.'
              : 'Added $added standard grade bands.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Could not add the standard scale: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteBand(String id) async {
    if (_editingId == id) _clearForm();
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.from('grade_bands').delete().eq('id', id);
      await _loadBands();
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not delete grade band: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _continue() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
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

  Widget _noticeBox(String text) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Brand.softGreen,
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

  Widget _bandCard(Map<String, dynamic> b, int index) {
    final useBlue = index.isEven;
    final colour = useBlue ? Brand.blue : Brand.green;
    final background = useBlue ? Brand.softBlue : Brand.softGreen;
    final isEditing = _editingId == b['id'];
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: isEditing ? Brand.blue : Brand.line,
        width: isEditing ? 2 : 1,
      ),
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
                  child: Icon(Icons.bar_chart_rounded, color: colour),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${b['code']}',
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
                        'From ${b['min_score']} · ${b['remark']}',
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
                  tooltip: 'Edit',
                  onPressed: _busy ? null : () => _startEdit(b),
                  style: IconButton.styleFrom(
                    backgroundColor: Brand.softBlue,
                    foregroundColor: Brand.blue,
                  ),
                  icon: const Icon(Icons.edit_rounded),
                ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: _busy
                      ? null
                      : () => _deleteBand(b['id'] as String),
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
    final editing = _editingId != null;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            CsLogo(height: 28),
            SizedBox(width: 10),
            Text('Grade bands'),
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
              _panel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _panelHeader(
                      editing ? Icons.edit_rounded : Icons.bar_chart_rounded,
                      Brand.blue,
                      Brand.softBlue,
                      editing ? 'Edit grade band' : 'Add a grade band',
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<String>(
                      initialValue: _scale,
                      decoration: const InputDecoration(
                        labelText: 'Report scale',
                        prefixIcon: Icon(
                          Icons.percent_rounded,
                          color: Brand.green,
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'full',
                          child: Text('Full term (out of 100)'),
                        ),
                        DropdownMenuItem(
                          value: 'half',
                          child: Text('Half term (out of 40)'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        _clearForm();
                        setState(() {
                          _scale = value;
                          _notice = null;
                        });
                        _loadBands();
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _level,
                      decoration: const InputDecoration(
                        labelText: 'Level',
                        prefixIcon: Icon(
                          Icons.school_rounded,
                          color: Brand.blue,
                        ),
                      ),
                      items: [
                        for (final entry in _levelNames.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        _clearForm();
                        setState(() {
                          _level = value;
                          _notice = null;
                        });
                        _loadBands();
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      decoration: const InputDecoration(
                        labelText: 'Grade, e.g. A1',
                        prefixIcon: Icon(
                          Icons.workspace_premium_rounded,
                          color: Brand.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _min,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _scale == 'half'
                            ? 'Minimum score, e.g. 30 (out of 40)'
                            : 'Minimum score, e.g. 75 (out of 100)',
                        prefixIcon: const Icon(
                          Icons.trending_up_rounded,
                          color: Brand.lime,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _remark,
                      decoration: const InputDecoration(
                        labelText: 'Remark, e.g. Excellent',
                        prefixIcon: Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: Brand.blue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _submitBand,
                        icon: Icon(
                          editing ? Icons.check_rounded : Icons.add_rounded,
                        ),
                        label: Text(
                          editing ? 'Save changes' : 'Add grade band',
                        ),
                      ),
                    ),
                    if (editing) ...[
                      const SizedBox(height: 12),
                      PressScale(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _clearForm,
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Cancel edit'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    PressScale(
                      child: OutlinedButton.icon(
                        onPressed: _busy || editing
                            ? null
                            : _applyStandardScale,
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: const Text('Use standard scale for this level'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _sectionTitle('Bands for this level (${_bands.length})'),
              if (_bands.isEmpty)
                _infoBox('No grade bands for this level yet.'),
              for (var i = 0; i < _bands.length; i++) _bandCard(_bands[i], i),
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
              if (_notice != null) _noticeBox(_notice!),
              if (_error != null) _messageBox(_error!),
            ],
          ),
        ),
      ),
    );
  }
}
