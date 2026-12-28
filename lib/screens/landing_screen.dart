import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/press_effects.dart';
import 'onboarding_screen.dart';
import 'sign_in_screen.dart';
import '../corner_sign_in_screen.dart';
import '../teacher_score_screen.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat(reverse: true);

  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..forward();

  @override
  void dispose() {
    _float.dispose();
    _enter.dispose();
    super.dispose();
  }

  Animation<double> _stagger(double start, double end) {
    return CurvedAnimation(
      parent: _enter,
      curve: Interval(start, end, curve: Curves.easeOut),
    );
  }

  Widget _fadeUp(Animation<double> animation, Widget child) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.15),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }

  Widget _featureCard({
    required IconData icon,
    required Color iconColour,
    required Color tileColour,
    required String title,
    required String subtitle,
  }) {
    return PressScale(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Brand.line),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tileColour,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColour, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Brand.navy,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Brand.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: Brand.softBlue,
                    alignment: Alignment.center,
                    child: AnimatedBuilder(
                      animation: _float,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, -10 * _float.value),
                        child: child,
                      ),
                      child: FadeTransition(
                        opacity: _stagger(0.0, 0.5),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 240,
                              height: 240,
                              decoration: const BoxDecoration(
                                color: Brand.softGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const CsLogo(height: 180),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _fadeUp(
                        _stagger(0.2, 0.6),
                        Text(
                          'Results, finished on time.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: Brand.navy,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _fadeUp(
                        _stagger(0.3, 0.7),
                        const Text(
                          'School results without the paper trail.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Brand.muted, fontSize: 14),
                        ),
                      ),
                      const SizedBox(height: 20),
                      _fadeUp(
                        _stagger(0.4, 0.8),
                        _featureCard(
                          icon: Icons.edit_outlined,
                          iconColour: Brand.blue,
                          tileColour: Brand.softBlue,
                          title: 'Teachers enter scores',
                          subtitle: 'Live totals, every change recorded',
                        ),
                      ),
                      const SizedBox(height: 10),
                      _fadeUp(
                        _stagger(0.5, 0.9),
                        _featureCard(
                          icon: Icons.description_outlined,
                          iconColour: Brand.green,
                          tileColour: Brand.softGreen,
                          title: 'Report cards in minutes',
                          subtitle: "Your school's colours and logo",
                        ),
                      ),
                      const SizedBox(height: 22),
                      _fadeUp(
                        _stagger(0.6, 1.0),
                        Column(
                          children: [
                            PressScale(
                              child: FilledButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const SignInScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.login),
                                label: const Text('Sign in'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            PressScale(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OnboardingScreen(),
                                  ),
                                ),
                                icon: const Icon(Icons.school_outlined),
                                label: const Text('Register your school'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            PressScale(
                              child: TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const CornerSignInScreen(),
                                  ),
                                ),
                                child: const Text('CornerStreams sign in'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            PressScale(
                              child: TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const TeacherScoreScreen(),
                                  ),
                                ),
                                child: const Text('Teacher scores (test)'),
                              ),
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
        ),
      ),
    );
  }
}
