import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/utils/loading_overlay.dart';
import 'package:task_tracker/presentation/providers/task_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/extensions/context_extension.dart';
import '../../../core/utils/extensions/widget_extensions.dart';
import '../../providers/auth_provider.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key});

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  Timer? timer;
  int resendCooldown = 60;
  bool canResend = false;
  late AuthProvider _authProvider;
  Timer? runningTimer;
  bool _argsRead = false;
  bool _isCheckingVerification = false;
  bool _isVerified = false;

  @override
  void initState() {
    super.initState();
    _authProvider = context.read<AuthProvider>();
    startVerificationCheck();
    startCooldown();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read route arguments only once
    if (!_argsRead) {
      _argsRead = true;
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final fromLogin = args?['fromLogin'] ?? false;
      if (fromLogin) {
        // Coming from login — allow immediate resend (skip initial cooldown)
        runningTimer?.cancel();
        setState(() {
          canResend = true;
          resendCooldown = 0;
        });
      }
    }
  }

  void startVerificationCheck() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 3), (_) {
      _checkVerification();
    });
  }

  Future<void> _checkVerification() async {
    if (!mounted || _isCheckingVerification || _isVerified) return;
    _isCheckingVerification = true;

    try {
      final user = _authProvider.firebaseAuth?.currentUser;
      if (user != null) {
        await user.reload();

        if (user.emailVerified) {
          _isVerified = true;
          timer?.cancel();
          timer = null;

          await _authProvider.setEmailVerify(true);
          if (!mounted) return;

          await context.withLoading(
            message:
                AppLocalizations.of(context)?.translate('email_verifying') ??
                'Email verifying...',
            future: Future.delayed(const Duration(seconds: 3), () async {
              await _authProvider.updateCollectionField(
                FirebaseCollections.users,
                'isEmailVerified',
                true,
              );
            }),
          );

          if (!mounted) return;

          context.read<TaskProvider>().initialize();

          if (_authProvider.userData == null ||
              (_authProvider.userData?.firstName ?? '').isEmpty) {
            AppRoutes.navigateAndRemoveUntil(context, AppRoutes.profileSetup);
          } else {
            AppRoutes.navigateAndRemoveUntil(context, AppRoutes.home);
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking email verification: $e');
    } finally {
      _isCheckingVerification = false;
    }
  }

  void startCooldown() {
    runningTimer?.cancel();
    if (!mounted) return;

    resendCooldown = 60;
    canResend = false;
    runningTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (resendCooldown <= 1) {
        t.cancel();
        setState(() {
          resendCooldown = 0;
          canResend = true;
        });
      } else {
        setState(() => resendCooldown--);
      }
    });
  }

  Future<void> resendEmail() async {
    if (!canResend) return;
    setState(() => canResend = false);
    try {
      await _authProvider.resendEmail();
    } catch (e) {
      debugPrint('Error resending email: $e');
    }
    if (!mounted) return;
    startCooldown();
  }

  @override
  void dispose() {
    runningTimer?.cancel();
    runningTimer = null;
    timer?.cancel();
    timer = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    final isCompact = context.isCompact;
    final isExpanded = context.isExpanded;
    final isShort = context.isShortViewport;

    // Responsive icon size
    final double iconSize = isShort
        ? 64.0
        : isCompact
        ? 120.0
        : 160.0;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Expanded (> 840 && height > 550): 2-pane split screen
            if (isExpanded) {
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 24,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Left visual hero pane
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.mark_email_read_outlined,
                                size: 180,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(height: 24),
                              Text(
                                loc?.verifyEmail ?? 'Verify your email',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 48),
                        // Right action pane with max width constraint
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: SingleChildScrollView(
                            physics: const ClampingScrollPhysics(),
                            child: Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      loc?.verifyEmailMsg ??
                                          "We have sent a verification link to your register email. Please verify your account to continue",
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    if ((_authProvider
                                                .firebaseAuth
                                                ?.currentUser
                                                ?.email ??
                                            '')
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.primary
                                              .withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          _authProvider
                                                  .firebaseAuth
                                                  ?.currentUser
                                                  ?.email ??
                                              '',
                                          textAlign: TextAlign.center,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    theme.colorScheme.primary,
                                              ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 28),
                                    _buildActionButtons(context, loc),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            // Medium (600 <= width <= 840) or Compact (width < 600 || height <= 550)
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isCompact ? double.infinity : 520,
                ),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: context.horizontalPadding,
                    vertical: isShort ? 16 : 24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.mark_email_read_outlined,
                        size: iconSize,
                        color: theme.colorScheme.primary,
                      ),
                      SizedBox(height: isShort ? 10 : 20),
                      Text(
                        loc?.verifyEmail ?? 'Verify your email',
                        style: isShort
                            ? theme.textTheme.titleLarge
                            : theme.textTheme.displaySmall,
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: isShort ? 8 : 12),
                      Text(
                        loc?.verifyEmailMsg ??
                            "We have sent a verification link to your register email. Please verify your account to continue",
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall,
                      ),
                      if ((_authProvider.firebaseAuth?.currentUser?.email ?? '')
                          .isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.08,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _authProvider.firebaseAuth?.currentUser?.email ??
                                '',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                      SizedBox(height: isShort ? 16 : 30),
                      _buildActionButtons(context, loc),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, AppLocalizations? loc) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        context.themedElevatedButton(
          onPressed: canResend ? resendEmail : null,
          label: canResend
              ? (loc?.resendEmail ?? "Resend Email")
              : "${loc?.resendIn ?? "Resend in"}"
                    " $resendCooldown s",
        ),
        const SizedBox(height: 16),
        context.themedOutlinedButton(
          onPressed: () async {
            runningTimer?.cancel();
            timer?.cancel();
            await _authProvider.logout();
            if (context.mounted) {
              context.read<TaskProvider>().reset();
              AppRoutes.navigateAndRemoveUntil(context, AppRoutes.login);
            }
          },
          label: loc?.anotherAccount ?? "Use another account",
        ),
      ],
    );
  }
}
