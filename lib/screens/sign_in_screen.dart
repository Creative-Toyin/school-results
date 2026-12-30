import 'package:flutter/material.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import 'admin_dashboard_screen.dart';
import '../teacher_score_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with TickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final Animation<double> _a1 = _stagger(0.0, 0.5);
  late final Animation<double> _a2 = _stagger(0.2, 0.7);
  late final Animation<double> _a3 = _stagger(0.35, 0.95);

  final _schoolCode = TextEditingController();
  final _teacherId = TextEditingController();
  final _teacherCode = TextEditingController();
  final _adminEmail = TextEditingController();
  final _adminPassword = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _tabs.dispose();
    _enter.dispose();
    _schoolCode.dispose();
    _teacherId.dispose();
    _teacherCode.dispose();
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

  Future<void> _goHome() async {
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser!.id;
    final row = await client
        .from('school_members')
        .select('role')
        .eq('user_id', uid)
        .inFilter('role', ['admin', 'principal'])
        .limit(1)
        .maybeSingle();
    final role = row?['role'] as String?;
    if (!mounted) return;
    final Widget page = (role == 'admin' || role == 'principal')
        ? const AdminDashboardScreen()
        : const TeacherScoreScreen();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => page),
      (route) => false,
    );
  }

  Future<void> _signIn(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await _goHome();
      return;
    } on SetupNotFinishedException {
      if (mounted) {
        setState(
          () => _error =
              "Your school's setup is not finished yet. Ask your admin.",
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Sign in failed. Check your details and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showForgot(String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forgot password?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                _fadeUp(_a1, _header()),
                const SizedBox(height: 20),
                _fadeUp(_a2, _tabSwitch()),
                const SizedBox(height: 16),
                _fadeUp(
                  _a3,
                  AnimatedBuilder(
                    animation: _tabs,
                    builder: (context, child) => AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, anim) =>
                          FadeTransition(opacity: anim, child: c),
                      child: KeyedSubtree(
                        key: ValueKey(_tabs.index),
                        child: _tabs.index == 0 ? _teacherForm() : _adminForm(),
                      ),
                    ),
                  ),
                ),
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
                  const CsLogo(height: 110),
                  const SizedBox(height: 16),
                  const Text(
                    'Welcome back',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Brand.navy,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "Sign in to manage your school's results.",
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

  Widget _tabSwitch() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Brand.line),
      ),
      child: TabBar(
        controller: _tabs,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: Brand.navy,
          borderRadius: BorderRadius.circular(999),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        labelColor: Colors.white,
        unselectedLabelColor: Brand.muted,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
        tabs: const [
          Tab(text: 'Teacher'),
          Tab(text: 'Admin'),
        ],
      ),
    );
  }

  Widget _teacherForm() {
    return _formShell(
      icon: Icons.person_rounded,
      iconColour: Brand.blue,
      title: 'Teacher sign in',
      children: [
        TextField(
          controller: _schoolCode,
          decoration: const InputDecoration(
            labelText: 'School code',
            prefixIcon: Icon(Icons.school_rounded, color: Brand.blue),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _teacherId,
          decoration: const InputDecoration(
            labelText: 'Teacher ID',
            prefixIcon: Icon(Icons.person_rounded, color: Brand.green),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _teacherCode,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Login code',
            prefixIcon: Icon(Icons.vpn_key_rounded, color: Brand.lime),
          ),
        ),
        const SizedBox(height: 20),
        PressScale(
          child: FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _signIn(
                    () => signInTeacher(
                      schoolCode: _schoolCode.text,
                      teacherId: _teacherId.text,
                      code: _teacherCode.text,
                    ),
                  ),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Sign in as teacher'),
          ),
        ),
        _forgotLink(
          'Ask your school admin. The admin can give you a new login code '
          'from the Staff page.',
        ),
      ],
    );
  }

  Widget _adminForm() {
    return _formShell(
      icon: Icons.admin_panel_settings_rounded,
      iconColour: Brand.green,
      title: 'Admin sign in',
      children: [
        TextField(
          controller: _adminEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.mail_rounded, color: Brand.blue),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _adminPassword,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_rounded, color: Brand.lime),
          ),
        ),
        const SizedBox(height: 20),
        PressScale(
          child: FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _signIn(
                    () => signInAdmin(
                      email: _adminEmail.text,
                      password: _adminPassword.text,
                    ),
                  ),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Sign in as admin'),
          ),
        ),
        _forgotLink(
          'Your admin password is not reset by email. Contact CornerStreams '
          'support, and they will help your school reset it.',
        ),
      ],
    );
  }

  Widget _forgotLink(String message) {
    return Center(
      child: TextButton(
        onPressed: () => _showForgot(message),
        child: const Text(
          'Forgot password?',
          style: TextStyle(color: Brand.blue, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _formShell({
    required IconData icon,
    required Color iconColour,
    required String title,
    required List<Widget> children,
  }) {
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
                  color: Brand.softBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColour),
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
          ),
          const SizedBox(height: 20),
          ...children,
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
