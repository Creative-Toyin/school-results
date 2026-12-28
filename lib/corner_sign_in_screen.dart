import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'corner_console_screen.dart';

const _navy = Color(0xFF0B2A4F);

class CornerSignInScreen extends StatefulWidget {
  const CornerSignInScreen({super.key});

  @override
  State<CornerSignInScreen> createState() => _CornerSignInScreenState();
}

class _CornerSignInScreenState extends State<CornerSignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final db = Supabase.instance.client;
      await db.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      final isAdmin = await db.rpc('is_corner_admin');
      if (isAdmin != true) {
        await db.auth.signOut();
        setState(() => _message = 'This account is not a CornerStreams admin.');
        return;
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const CornerConsoleScreen()),
      );
    } on AuthException catch (e) {
      setState(() => _message = e.message);
    } catch (e) {
      setState(() => _message = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CornerStreams sign in'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _message!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _signIn,
                child: Text(_busy ? 'Signing in...' : 'Sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
