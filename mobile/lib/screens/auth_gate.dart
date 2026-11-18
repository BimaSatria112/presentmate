import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/prefs.dart';
import '../providers/auth_provider.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'splash_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _minElapsed = false;
  bool? _onboardingDone;

  @override
  void initState() {
    super.initState();

    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _minElapsed = true);
    });

    context.read<AppPrefs>().isOnboardingDone().then((done) {
      if (mounted) setState(() => _onboardingDone = done);
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<AuthProvider>().status;

    if (status == AuthStatus.unauthenticated) {
      // Tutup halaman yang masih terbuka bila sesi berakhir di tengah proses.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }

    if (!_minElapsed || _onboardingDone == null) return const SplashScreen();

    return switch (status) {
      AuthStatus.unknown => const SplashScreen(),
      AuthStatus.authenticated => const DashboardScreen(),
      AuthStatus.unauthenticated => _onboardingDone!
          ? const LoginScreen()
          : OnboardingScreen(onFinished: () => setState(() => _onboardingDone = true)),
    };
  }
}