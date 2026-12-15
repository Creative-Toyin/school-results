import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
// import 'home_screen.dart';
import 'school_profile_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _schoolName = TextEditingController();
  final _schoolCode = TextEditingController();
  final _adminEmail = TextEditingController();
  final _adminPassword = TextEditingController();
  bool _accepted = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _schoolName.dispose();
    _schoolCode.dispose();
    _adminEmail.dispose();
    _adminPassword.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_accepted) {
      setState(() => _error = 'Please accept the terms to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.functions.invoke(
        'register-school',
        body: {
          'schoolName': _schoolName.text.trim(),
          'schoolCode': _schoolCode.text.trim(),
          'adminEmail': _adminEmail.text.trim(),
          'adminPassword': _adminPassword.text,
          'termsVersion': 'v1',
        },
      );
      await Supabase.instance.client.auth.signInWithPassword(
        email: _adminEmail.text.trim(),
        password: _adminPassword.text,
      );
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SchoolProfileScreen()),
        (_) => false,
      );
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not register the school: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register your school')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              TextField(
                controller: _schoolName,
                decoration: const InputDecoration(labelText: 'School name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _schoolCode,
                decoration: const InputDecoration(
                  labelText: 'School code (for teachers to sign in)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _adminEmail,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Admin email'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _adminPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Admin password (8+ characters)',
                ),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _accepted,
                onChanged: (v) => setState(() => _accepted = v ?? false),
                title: const Text('I accept the CornerStreams terms and data notice'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _register,
                child: const Text('Register school'),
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