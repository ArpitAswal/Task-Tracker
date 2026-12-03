// Splash Screen to determine initial route
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/services/storage_service.dart';
import '../../providers/auth_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _handleNavigation();
  }

  Future<void> _handleNavigation() async {
    // Wait for splash animations/delays
    await Future.delayed(const Duration(seconds: 5));

    if (!mounted) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final onboardingCompleted =
        StorageService().readBool(StorageKeys.onboardingCompleted) ?? false;

    String nextRoute = AppRoutes.onboarding;

    final isEmailVerified =
        authProvider.isEmailVerify ||
        (authProvider.firebaseAuth?.currentUser?.emailVerified ?? false);

    if (authProvider.isAuthenticated) {
      if (isEmailVerified) {
        nextRoute = AppRoutes.home;
      } else {
        nextRoute = AppRoutes.emailVerify;
      }
    } else if (onboardingCompleted) {
      nextRoute = AppRoutes.login;
    }

    // Safely remove the splash screen from the backstack completely
    Navigator.of(context).pushReplacementNamed(nextRoute);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isShort = context.isShortViewport;
    // Scale app brand title across M3 Display/Headline tokens by viewport class
    final titleStyle =
        (context.isExpanded
                ? theme.textTheme.displayMedium
                : (context.isMedium
                      ? theme.textTheme.displaySmall
                      : theme.textTheme.headlineLarge))
            ?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.horizontalPadding,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Lottie.asset(
                  AppConstants.splashLottie,
                  height: isShort
                      ? (context.screenHeight * 0.42).clamp(120.0, 200.0)
                      : context.screenHeight * (context.isTablet ? 0.45 : 0.3),
                ),
                SizedBox(height: isShort ? 8 : 16),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    AppConstants.appName,
                    style: titleStyle,
                    textAlign: TextAlign.center,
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
