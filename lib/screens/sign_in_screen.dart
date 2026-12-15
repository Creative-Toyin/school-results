import 'package:flutter/material.dart';
import '../auth/auth_service.dart';
import 'home_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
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
    _schoolCode.dispose();
    _teacherId.dispose();
    _teacherCode.dispose();
    _adminEmail.dispose();
    _adminPassword.dispose();
    super.dispose();
  }

  Future<void> _signIn(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Sign in failed. Check your details and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign in'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [Tab(text: 'Teacher'), Tab(text: 'Admin')],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [_teacherForm(), _adminForm()],
      ),
    );
  }

  Widget _teacherForm() {
    return _formShell([
      TextField(
        controller: _schoolCode,
        decoration: const InputDecoration(labelText: 'School code'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _teacherId,
        decoration: const InputDecoration(labelText: 'Teacher ID'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _teacherCode,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Login code'),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _signIn(() => signInTeacher(
                  schoolCode: _schoolCode.text,
                  teacherId: _teacherId.text,
                  code: _teacherCode.text,
                )),
        child: const Text('Sign in as teacher'),
      ),
    ]);
  }

  Widget _adminForm() {
    return _formShell([
      TextField(
        controller: _adminEmail,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email'),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _adminPassword,
        obscureText: true,
        decoration: const InputDecoration(labelText: 'Password'),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy
            ? null
            : () => _signIn(() => signInAdmin(
                  email: _adminEmail.text,
                  password: _adminPassword.text,
                )),
        child: const Text('Sign in as admin'),
      ),
    ]);
  }

  Widget _formShell(List<Widget> children) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            ...children,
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
    );
  }
}