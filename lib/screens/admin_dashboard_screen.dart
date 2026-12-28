// ignore_for_file: unused_import

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/press_effects.dart';
import '../widgets/setup_status_banner.dart';
import 'landing_screen.dart';
import 'assignments_screen.dart';
import 'classes_screen.dart';
import 'audit_log_screen.dart';
import '../results_screen.dart';
import 'comment_bank_screen.dart';
import 'grade_bands_screen.dart';
import 'school_profile_screen.dart';
import 'staff_screen.dart';
import 'students_screen.dart';
import 'subjects_screen.dart';
import '../admin_term_screen.dart';
import '../principal_review_screen.dart';

class _QuickTile {
  final String title;
  final String subtitle;
  final IconData icon;
  const _QuickTile(this.title, this.subtitle, this.icon);
}

const List<_QuickTile> _quickTiles = [
  _QuickTile('School profile', 'Name, colours, logo', Icons.business_rounded),
  _QuickTile('Classes', 'Class teachers', Icons.grid_view_rounded),
  _QuickTile('Subjects', 'Teachers and splits', Icons.menu_book_rounded),
  _QuickTile('Students', 'Upload and edit', Icons.groups_rounded),
  _QuickTile('Staff', 'Logins and codes', Icons.badge_rounded),
  _QuickTile('Assignments', 'Teacher per subject', Icons.assignment_rounded),
  _QuickTile('Grades and scoring', 'Frame and factor', Icons.bar_chart_rounded),
  _QuickTile('Half term', 'Reports and comments', Icons.description_rounded),
  _QuickTile('Full term', 'Reports and comments', Icons.calendar_month_rounded),
  _QuickTile(
    'Review and publish',
    'Principal approval',
    Icons.verified_user_rounded,
  ),
  _QuickTile('Terms and reports', 'Active term', Icons.event_note_rounded),
  _QuickTile('Audit log', 'Every change', Icons.history_rounded),
];

const List<String> _navLabels = [
  'Home',
  'Classes',
  'Results',
  'Notifications',
  'More',
];

void _soon(BuildContext context, String name) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$name: next step')));
}

void _openPage(BuildContext context, String name) {
  final Widget? page = switch (name) {
    'School profile' => SchoolProfileScreen(),
    'Classes' => ClassesScreen(),
    'Subjects' => SubjectsScreen(),
    'Students' => StudentsScreen(),
    'Staff' => StaffScreen(),
    'Assignments' => AssignmentsScreen(),
    'Grades and scoring' => GradeBandsScreen(),
    'Half term' => CommentBankScreen(report: 'half_term'),
    'Full term' => CommentBankScreen(report: 'full_term'),
    'Audit log' => AuditLogScreen(),
    'Results' => ResultsScreen(),
    'Terms and reports' => AdminTermScreen(),
    'Review and publish' => PrincipalReviewScreen(),
    _ => null,
  };

  if (page == null) {
    _soon(context, name);
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: Brand.wash,
      drawer: const _AdminDrawer(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {
          if (i != 0) _openPage(context, _navLabels[i]);
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'Classes',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Results',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_rounded),
            label: 'Notifications',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_rounded),
            label: 'More',
          ),
        ],
      ),
      body: FadeSlideIn(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 8,
                20,
                40,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Brand.navy, Brand.blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Spacer(),
                      IconButton(
                        tooltip: 'Menu',
                        onPressed: () => Scaffold.of(context).openDrawer(),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white24,
                        ),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Hello, Admin',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Signed in as $email',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'First term · Half term open',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -26),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Brand.line),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1A0B2A4F),
                        blurRadius: 24,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.search_rounded, color: Brand.muted),
                      SizedBox(width: 10),
                      Text(
                        'Search classes, teachers, students',
                        style: TextStyle(color: Brand.muted, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SetupStatusBanner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
              child: Row(
                children: [
                  const Text(
                    'Quick access',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Brand.navy,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _soon(context, 'View all'),
                    child: const Text(
                      'View all',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Brand.blue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.98,
                children: [
                  for (var i = 0; i < _quickTiles.length; i++)
                    _tile(context, i),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Upcoming',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Brand.navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Brand.line),
                    ),
                    child: Column(
                      children: [
                        _deadline(
                          'JAN',
                          'First term CA deadline',
                          'CA records lock once submitted',
                          'Next',
                          Brand.blue,
                          Brand.softBlue,
                        ),
                        const Divider(height: 1, color: Brand.line),
                        _deadline(
                          'APR',
                          'Second term CA deadline',
                          'Set in the school calendar',
                          'Later',
                          Brand.navy,
                          Brand.wash,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, int i) {
    final tile = _quickTiles[i];
    final row = i ~/ 3;
    final col = i % 3;
    final k = (row + col) % 3;
    const colours = [Brand.green, Brand.navy, Brand.blue];
    const tints = [Brand.softGreen, Color(0xFFE6EBF2), Brand.softBlue];

    return PressScale(
      child: Material(
        color: tints[k],
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openPage(context, tile.title),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colours[k],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(tile.icon, color: Colors.white, size: 19),
                ),
                const Spacer(),
                Text(
                  tile.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Brand.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  tile.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Brand.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _deadline(
    String month,
    String title,
    String subtitle,
    String tag,
    Color colour,
    Color background,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 48,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text(
                  month,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: colour,
                  ),
                ),
                const Text(
                  'CA',
                  style: TextStyle(fontSize: 11, color: Brand.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Brand.navy,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: Brand.muted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              tag,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colour,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminDrawer extends StatelessWidget {
  const _AdminDrawer();

  Future<void> _signOut(BuildContext context) async {
    await Supabase.instance.client.auth.signOut();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LandingScreen()),
      (_) => false,
    );
  }

  Widget _group(String label) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: Brand.muted,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _item(BuildContext context, IconData icon, String label) {
    return ListTile(
      leading: Icon(icon, color: Brand.navy),
      title: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, color: Brand.navy),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: Brand.muted),
      onTap: () {
        Navigator.pop(context);
        _soon(context, label);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';

    return Drawer(
      width: 300,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Brand.navy, Brand.blue],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Admin',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _group('School'),
                  _item(context, Icons.business_rounded, 'School profile'),
                  _item(context, Icons.grid_view_rounded, 'Classes'),
                  _item(context, Icons.badge_rounded, 'Staff'),
                  _group('Academics'),
                  _item(context, Icons.menu_book_rounded, 'Subjects'),
                  _item(context, Icons.groups_rounded, 'Students'),
                  _item(context, Icons.assignment_rounded, 'Assignments'),
                  _item(context, Icons.bar_chart_rounded, 'Grades and scoring'),
                  _group('Results'),
                  _item(context, Icons.event_note_rounded, 'Terms and reports'),
                  _item(context, Icons.history_rounded, 'Audit log'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: OutlinedButton.icon(
                onPressed: () => _signOut(context),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
