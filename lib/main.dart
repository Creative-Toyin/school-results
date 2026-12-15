import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/landing_screen.dart';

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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0A5DB5)),
        useMaterial3: true,
      ),
      home: const LandingScreen(),
    );
  }
}