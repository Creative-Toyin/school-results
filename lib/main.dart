import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/landing_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: const String.fromEnvironment('SUPABASE_URL'),
    anonKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
  );
  runApp(const CornerStreamsApp());
}

class CornerStreamsApp extends StatelessWidget {
  const CornerStreamsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CornerStreams',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const LandingScreen(),
    );
  }
}