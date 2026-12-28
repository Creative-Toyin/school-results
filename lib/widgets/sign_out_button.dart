import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../screens/landing_screen.dart';
import '../theme/app_theme.dart';

/// A labelled sign-out button for the top bar. Signs out and returns to the landing screen.
Widget signOutButton(BuildContext context) {
  return Padding(
    padding: const EdgeInsets.only(right: 4),
    child: TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: Brand.navy,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      icon: const Icon(Icons.logout_rounded, size: 20),
      label: const Text(
        'Sign out',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      onPressed: () async {
        await Supabase.instance.client.auth.signOut();
        if (!context.mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LandingScreen()),
          (_) => false,
        );
      },
    ),
  );
}
