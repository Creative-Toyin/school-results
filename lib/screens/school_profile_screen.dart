import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../theme/logo_colours.dart';
import '../theme/school_colours.dart';
import '../widgets/press_effects.dart';
import 'home_screen.dart';

class SchoolProfileScreen extends StatefulWidget {
  const SchoolProfileScreen({super.key});

  @override
  State<SchoolProfileScreen> createState() => _SchoolProfileScreenState();
}

class _SchoolProfileScreenState extends State<SchoolProfileScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _contactEmail = TextEditingController();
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
    _address.dispose();
    _phone.dispose();
    _contactEmail.dispose();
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
          .limit(1)
          .single();
      final school = await client
          .from('schools')
          .select(
            'id, name, address, phone, contact_email, primary_color, secondary_color, accent_color, logo_path',
          )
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
        _address.text = (school['address'] as String?) ?? '';
        _phone.text = (school['phone'] as String?) ?? '';
        _contactEmail.text = (school['contact_email'] as String?) ?? '';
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
      await client.storage
          .from('school-logos')
          .uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              upsert: true,
              contentType: picked.mimeType ?? 'image/png',
            ),
          );
      await client
          .from('schools')
          .update({'logo_path': path})
          .eq('id', _schoolId!);
      final url = await client.storage
          .from('school-logos')
          .createSignedUrl(path, 3600);
      if (!mounted) return;
      setState(() {
        _logoPath = path;
        _logoUrl = url;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Logo uploaded')));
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
      setState(
        () => _error = 'The main and second colours must be dark enough for white text. Pick a darker shade.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client
          .from('schools')
          .update({
            'name': _name.text.trim(),
            'address': _address.text.trim(),
            'phone': _phone.text.trim(),
            'contact_email': _contactEmail.text.trim(),
            'primary_color': toHex(colours.primary),
            'secondary_color': toHex(colours.secondary),
            'accent_color': toHex(colours.accent),
            'theme_color': toHex(colours.primary),
          })
          .eq('id', _schoolId!);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('School profile saved')));
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Goes back to the screen that opened this one. If there is none, opens Home.
  void _continue() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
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

  Widget _logoBox() {
    final Widget child = _logoUrl == null
        ? const Icon(Icons.school_rounded, size: 44, color: Brand.blue)
        : Image.network(_logoUrl!, width: 96, height: 96, fit: BoxFit.contain);
    return Container(
      width: 120,
      height: 120,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Brand.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _colourField(String label, TextEditingController controller) {
    final colour = parseHex(controller.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colour ?? Brand.line,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Brand.line),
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
                errorText: colour == null
                    ? 'Use a hex code like #0A5DB5'
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(SchoolColours? c) {
    if (c == null) {
      return const Text(
        'Type three valid hex codes to see your colours.',
        style: TextStyle(color: Brand.muted),
      );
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
            border: Border.all(color: Brand.line),
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                color: c.primary,
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'Term 1 results',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ),
              Container(
                width: double.infinity,
                color: c.secondary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Subject',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'Total',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 24),
                    Text(
                      'Grade',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'A1',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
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
      appBar: AppBar(
        title: const Row(
          children: [
            CsLogo(height: 28),
            SizedBox(width: 10),
            Text('School profile'),
          ],
        ),
      ),
      body: _schoolId == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
            )
          : Center(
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
                          Center(child: _logoBox()),
                          const SizedBox(height: 16),
                          PressScale(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _uploadLogo,
                              icon: const Icon(Icons.upload_rounded),
                              label: const Text('Upload school logo'),
                            ),
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: _name,
                            decoration: const InputDecoration(
                              labelText: 'School name',
                              prefixIcon: Icon(
                                Icons.school_rounded,
                                color: Brand.blue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _address,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'School address',
                              prefixIcon: Icon(
                                Icons.location_on_rounded,
                                color: Brand.blue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'School phone numbers',
                              prefixIcon: Icon(
                                Icons.phone_rounded,
                                color: Brand.blue,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _contactEmail,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'School email',
                              prefixIcon: Icon(
                                Icons.mail_rounded,
                                color: Brand.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('Your colours'),
                    _panel(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _panelHeader(
                            Icons.palette_rounded,
                            Brand.lime,
                            Brand.softGreen,
                            'Pick three colours',
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Main: headers and buttons. Second: table headings. Highlight: badges and accents.',
                            style: TextStyle(fontSize: 13, color: Brand.muted),
                          ),
                          const SizedBox(height: 16),
                          _colourField('Main colour', _primary),
                          _colourField('Second colour', _secondary),
                          _colourField('Highlight colour', _accent),
                          PressScale(
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _suggestFromLogo,
                              icon: const Icon(Icons.auto_awesome_rounded),
                              label: const Text('Suggest colours from logo'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          PressScale(
                            child: OutlinedButton.icon(
                              onPressed: _useBrandColours,
                              icon: const Icon(Icons.color_lens_rounded),
                              label: const Text('Use CornerStreams colours'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _sectionTitle('Preview'),
                    _panel(child: _preview(colours)),
                    const SizedBox(height: 24),
                    PressScale(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _save,
                        icon: const Icon(Icons.save_rounded),
                        label: const Text('Save'),
                      ),
                    ),
                    const SizedBox(height: 12),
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
