import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/logo_colours.dart';
import '../theme/school_colours.dart';
import 'home_screen.dart';

class SchoolProfileScreen extends StatefulWidget {
  const SchoolProfileScreen({super.key});

  @override
  State<SchoolProfileScreen> createState() => _SchoolProfileScreenState();
}

class _SchoolProfileScreenState extends State<SchoolProfileScreen> {
  final _name = TextEditingController();
  final _primary = TextEditingController();
  final _secondary = TextEditingController();
  final _accent = TextEditingController();
  String? _schoolId;
  String? _logoPath;
  String? _logoUrl;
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
    _primary.dispose();
    _secondary.dispose();
    _accent.dispose();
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
          .single();
      final school = await client
          .from('schools')
          .select('id, name, primary_color, secondary_color, accent_color, logo_path')
          .eq('id', membership['school_id'])
          .single();
      final logoPath = school['logo_path'] as String?;
      String? logoUrl;
      if (logoPath != null) {
        logoUrl = await client.storage
            .from('school-logos')
            .createSignedUrl(logoPath, 3600);
      }
      if (!mounted) return;
      setState(() {
        _schoolId = school['id'] as String;
        _name.text = school['name'] as String;
        _primary.text = school['primary_color'] as String;
        _secondary.text = school['secondary_color'] as String;
        _accent.text = school['accent_color'] as String;
        _logoPath = logoPath;
        _logoUrl = logoUrl;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load school: $e');
    }
  }

  Future<void> _uploadLogo() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      imageQuality: 85,
    );
    if (picked == null || _schoolId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final client = Supabase.instance.client;
      final bytes = await picked.readAsBytes();
      final path = '$_schoolId/logo';
      await client.storage.from('school-logos').uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: picked.mimeType ?? 'image/png',
            ),
          );
      await client.from('schools').update({'logo_path': path}).eq('id', _schoolId!);
      final url = await client.storage.from('school-logos').createSignedUrl(path, 3600);
      if (!mounted) return;
      setState(() {
        _logoPath = path;
        _logoUrl = url;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logo uploaded')),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not upload logo: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Reads the saved logo and fills in three suggested colours.
  Future<void> _suggestFromLogo() async {
    if (_logoPath == null) {
      setState(() => _error = 'Upload a logo first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await Supabase.instance.client.storage
          .from('school-logos')
          .download(_logoPath!);
      final colours = await suggestFromLogo(bytes);
      if (!mounted) return;
      setState(() {
        _primary.text = toHex(colours.primary);
        _secondary.text = toHex(colours.secondary);
        _accent.text = toHex(colours.accent);
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not read the logo: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // The three colours as typed, or null if any hex code is not valid.
  SchoolColours? _currentColours() {
    final p = parseHex(_primary.text);
    final s = parseHex(_secondary.text);
    final a = parseHex(_accent.text);
    if (p == null || s == null || a == null) return null;
    return SchoolColours(primary: p, secondary: s, accent: a);
  }

  void _useBrandColours() {
    setState(() {
      _primary.text = '#0A5DB5';
      _secondary.text = '#15963A';
      _accent.text = '#4EAE2A';
    });
  }

  Future<void> _save() async {
    final colours = _currentColours();
    if (colours == null) {
      setState(() => _error = 'Each colour must be a hex code like #0A5DB5.');
      return;
    }
    if (!isReadable(colours.primary) || !isReadable(colours.secondary)) {
      setState(() => _error =
          'The main and second colours must be dark enough for white text. Pick a darker shade.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.from('schools').update({
        'name': _name.text.trim(),
        'primary_color': toHex(colours.primary),
        'secondary_color': toHex(colours.secondary),
        'accent_color': toHex(colours.accent),
        'theme_color': toHex(colours.primary),
      }).eq('id', _schoolId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('School profile saved')),
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save: $e');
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

  Widget _logoBox() {
    if (_logoUrl == null) {
      return Container(
        width: 96,
        height: 96,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.black12),
        ),
        child: const Icon(Icons.school, size: 40, color: Colors.black38),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(_logoUrl!, width: 96, height: 96, fit: BoxFit.contain),
    );
  }

  Widget _colourField(String label, TextEditingController controller) {
    final colour = parseHex(controller.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colour ?? Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.black12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: label,
                hintText: '#0A5DB5',
                errorText: colour == null ? 'Use a hex code like #0A5DB5' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(SchoolColours? c) {
    if (c == null) {
      return const Text('Type three valid hex codes to see your colours.');
    }
    final problems = [
      if (!isReadable(c.primary)) 'main',
      if (!isReadable(c.secondary)) 'second',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.black12),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: c.primary,
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'Term 1 results',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
              Container(
                width: double.infinity,
                color: c.secondary,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: const Row(
                  children: [
                    Expanded(child: Text('Subject', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                    Text('Total', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    SizedBox(width: 24),
                    Text('Grade', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Expanded(child: Text('Mathematics')),
                    const Text('89'),
                    const SizedBox(width: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text('A1', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.black87)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (problems.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'White text is hard to read on the ${problems.join(' and ')} colour. Pick a darker shade.',
              style: const TextStyle(color: Colors.orange),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colours = _currentColours();
    return Scaffold(
      appBar: AppBar(title: const Text('School profile')),
      body: _schoolId == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, style: const TextStyle(color: Colors.red)),
                    ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Center(child: _logoBox()),
                    const SizedBox(height: 12),
                    Center(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _uploadLogo,
                        icon: const Icon(Icons.upload),
                        label: const Text('Upload school logo'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'School name'),
                    ),
                    const SizedBox(height: 24),
                    const Text('Your colours', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 4),
                    const Text('Main: headers and buttons. Second: table headings. Highlight: badges and accents.'),
                    const SizedBox(height: 16),
                    _colourField('Main colour', _primary),
                    _colourField('Second colour', _secondary),
                    _colourField('Highlight colour', _accent),
                    OutlinedButton(
                      onPressed: _busy ? null : _suggestFromLogo,
                      child: const Text('Suggest colours from logo'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _useBrandColours,
                      child: const Text('Use CornerStreams colours'),
                    ),
                    const SizedBox(height: 24),
                    const Text('Preview', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 12),
                    _preview(colours),
                    const SizedBox(height: 32),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: const Text('Save'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _continue,
                      child: const Text('Continue'),
                    ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(top: 16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(_error!, style: const TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}