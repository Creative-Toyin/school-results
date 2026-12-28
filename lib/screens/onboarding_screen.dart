import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final Animation<double> _a1 = _stagger(0.0, 0.5);
  late final Animation<double> _a2 = _stagger(0.25, 0.9);
  late final Animation<double> _a3 = _stagger(0.45, 1.0);

  final _schoolName = TextEditingController();
  final _schoolCode = TextEditingController();
  final _adminEmail = TextEditingController();
  final _adminPassword = TextEditingController();
  bool _accepted = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _enter.dispose();
    _schoolName.dispose();
    _schoolCode.dispose();
    _adminEmail.dispose();
    _adminPassword.dispose();
    super.dispose();
  }

  Animation<double> _stagger(double start, double end) {
    return CurvedAnimation(
      parent: _enter,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
  }

  Widget _fadeUp(Animation<double> animation, Widget child) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.12),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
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
        MaterialPageRoute(builder: (_) => const HomeScreen()),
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                _fadeUp(_a1, _header()),
                const SizedBox(height: 20),
                _fadeUp(_a2, _formCard()),
                const SizedBox(height: 24),
                const Text(
                  'Taking Away the Paper Trap',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Brand.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Brand.softBlue, Colors.white],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 140,
              height: 140,
              decoration: const BoxDecoration(
                color: Brand.softGreen,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -50,
            left: -30,
            child: Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                color: Brand.softGreen,
                shape: BoxShape.circle,
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
              child: Column(
                children: [
                  const CsLogo(height: 100),
                  const SizedBox(height: 16),
                  const Text(
                    'Register your school',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Brand.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Set up your school in a few minutes.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, color: Brand.muted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _formCard() {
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Brand.softGreen,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.add_business_rounded,
                  color: Brand.green,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'School details',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Brand.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _schoolName,
            decoration: const InputDecoration(
              labelText: 'School name',
              prefixIcon: Icon(Icons.school_rounded, color: Brand.blue),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _schoolCode,
            decoration: const InputDecoration(
              labelText: 'School code (for teachers to sign in)',
              prefixIcon: Icon(Icons.tag_rounded, color: Brand.green),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminEmail,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Admin email',
              prefixIcon: Icon(Icons.mail_rounded, color: Brand.blue),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _adminPassword,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Admin password (8+ characters)',
              prefixIcon: Icon(Icons.lock_rounded, color: Brand.lime),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Brand.wash,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Brand.line),
            ),
            child: CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              activeColor: Brand.green,
              controlAffinity: ListTileControlAffinity.leading,
              value: _accepted,
              onChanged: (v) => setState(() => _accepted = v ?? false),
              title: const Text(
                'I accept the CornerStreams terms and data notice',
                style: TextStyle(fontSize: 14, color: Brand.navy),
              ),
            ),
          ),
          const SizedBox(height: 20),
          PressScale(
            child: FilledButton.icon(
              onPressed: _busy ? null : _register,
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Register school'),
            ),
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
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
        ],
      ),
    );
  }
}
