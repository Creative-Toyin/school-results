import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/landing_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://fdkvjzevcyyrqvcazwkc.supabase.co',
    // anonKey: 'sb_publishable_xeNz_ngkx-r1Mp_OPwmeOg_mBMrz2vf',
    publishableKey: 'sb_publishable_xeNz_ngkx-r1Mp_OPwmeOg_mBMrz2vf',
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
