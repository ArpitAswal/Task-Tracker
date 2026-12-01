import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/data/models/image_data.dart';
import 'package:task_tracker/presentation/widgets/common/app_image.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/app_validators.dart';
import '../../../core/utils/curved_clipper.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/extensions/context_extension.dart';
import '../../../core/utils/extensions/widget_extensions.dart';
import '../../../core/utils/loading_overlay.dart';
import '../../../core/utils/message_utils.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/custom_text_form_fields.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () {
        AppRoutes.navigateTo(
          context,
          AppRoutes.terms,
          arguments: {
            'title':
                AppLocalizations.of(context)?.termsService ??
                'Terms of Service',
            'assetPath': 'assets/legal/terms.md',
          },
        );
      };
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () {
        AppRoutes.navigateTo(
          context,
          AppRoutes.privacy,
          arguments: {
            'title':
                AppLocalizations.of(context)?.privacyPolicy ?? 'Privacy Policy',
            'assetPath': 'assets/legal/privacy.md',
          },
        );
      };
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _handleSignup() async {
    // Clear any previous errors
    context.read<AuthProvider>().clearError();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final loc = AppLocalizations.of(context);

    // ✨ Use LoadingOverlay
    final success = await context.withLoading(
      message: loc?.translate('signing_up') ?? 'Signing up...', // or localized
      future: context.read<AuthProvider>().register(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      ),
    );

    if (!mounted) return;

    if (success) {
      // ✨ Use context extensions
      context.showSuccess('signup_success');
      AppRoutes.navigateAndRemoveUntil(
        context,
        AppRoutes.emailVerify,
        arguments: {'fromLogin': false},
      );
    } else {
      // ✨ Use MessageUtils
      debugPrint(
        "# AppError:---> ${context.read<AuthProvider>().errorMessage}",
      );
      context.showError(
        context.read<AuthProvider>().errorMessage ?? 'signup_failed',
      );
    }
  }

  void _navigateToLogin() {
    if (AppRoutes.canPop(context)) {
      AppRoutes.pop(context);
    } else {
      AppRoutes.navigateAndRemoveUntil(context, AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final size = MediaQuery.of(context).size;
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: (context.isTablet) ? 48 : 24.0,
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              SizedBox(height: size.height * 0.05),

                              // Image
                              AppImage(
                                image: const AppImageData.asset(
                                  AppConstants.signupImage,
                                ),
                                fit: BoxFit.cover,
                                height: size.height * 0.2,
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    Icons.person_add_alt_1,
                                    size: size.height * 0.15,
                                    color: theme.colorScheme.primary,
                                  );
                                },
                              ),

                              SizedBox(height: size.height * 0.025),

                              // Title
                              Text(
                                localization.signupTitle,
                                style: theme.textTheme.displayMedium,
                              ),

                              const SizedBox(height: 4),

                              // Subtitle
                              RichText(
                                textAlign: TextAlign.center,
                                text: TextSpan(
                                  text: localization.signupSubtitle,
                                  style: (context.isTablet)
                                      ? theme.textTheme.titleLarge?.copyWith(
                                          color:
                                              theme.textTheme.bodySmall?.color,
                                          fontWeight: theme
                                              .textTheme
                                              .bodySmall
                                              ?.fontWeight,
                                        )
                                      : theme.textTheme.bodySmall,
                                  children: [
                                    TextSpan(
                                      text: ' ${localization.termsService}',
                                      recognizer: _termsRecognizer,
                                      style: (context.isTablet)
                                          ? theme.textTheme.titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      theme.colorScheme.primary,
                                                )
                                          : theme.textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: theme.colorScheme.primary,
                                            ),
                                    ),
                                    TextSpan(
                                      text: ' ${localization.privacyPolicy}',
                                      recognizer: _privacyRecognizer,
                                      style: (context.isTablet)
                                          ? theme.textTheme.titleLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      theme.colorScheme.primary,
                                                )
                                          : theme.textTheme.bodySmall?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: theme.colorScheme.primary,
                                            ),
                                    ),
                                  ],
                                ),
                              ),

                              SizedBox(height: size.height * 0.03),

                              AutofillGroup(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Email Field
                                    EmailTextField(
                                      controller: _emailController,
                                      focusNode: _emailFocusNode,
                                      labelText: localization.emailAddress,
                                      textInputAction: TextInputAction.next,
                                      validator: (value) =>
                                          Validators.validateEmail(
                                            value,
                                            errorMessage:
                                                localization.emailRequired,
                                            context: context,
                                          ),
                                    ),

                                    const SizedBox(height: 16),

                                    // Password Field
                                    PasswordTextField(
                                      controller: _passwordController,
                                      focusNode: _passwordFocusNode,
                                      labelText: localization.password,
                                      autofillHints: const [
                                        AutofillHints.newPassword,
                                      ],
                                      textInputAction: TextInputAction.next,
                                      validator: (value) =>
                                          Validators.validatePassword(
                                            value,
                                            errorMessage:
                                                localization.passwordRequired,
                                            context: context,
                                          ),
                                      onFieldSubmitted: (_) => FocusScope.of(
                                        context,
                                      ).requestFocus(_confirmPasswordFocusNode),
                                    ),

                                    // Password requirements hint
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 6,
                                        left: 4,
                                        bottom: 4,
                                      ),
                                      child: Text(
                                        ' • ${localization.passwordMinLength}\n • ${localization.passwordOneUppercase}\n • ${localization.passwordOneNumber}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: theme.colorScheme.onSurface
                                                  .withValues(alpha: 0.6),
                                              fontSize: context.isTablet
                                                  ? 14
                                                  : 11,
                                            ),
                                      ),
                                    ),

                                    const SizedBox(height: 12),

                                    // Confirm Password Field
                                    PasswordTextField(
                                      controller: _confirmPasswordController,
                                      focusNode: _confirmPasswordFocusNode,
                                      labelText: localization.confirmPassword,
                                      autofillHints: const [
                                        AutofillHints.newPassword,
                                      ],
                                      textInputAction: TextInputAction.done,
                                      validator: (value) =>
                                          Validators.validateConfirmPassword(
                                            value,
                                            _passwordController.text,
                                            context: context,
                                          ),
                                      onFieldSubmitted: (_) => _handleSignup(),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 24),

                              // Register Button
                              context.themedElevatedButton(
                                label: localization.signup,
                                onPressed: _handleSignup,
                              ),

                              SizedBox(height: (context.isTablet) ? 8 : 0),
                              // Login Link
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    localization.alreadyHaveAccount,
                                    style: (context.isTablet)
                                        ? theme.textTheme.bodyMedium
                                        : theme.textTheme.bodyLarge,
                                  ),
                                  SizedBox(width: (context.isTablet) ? 8 : 0),
                                  TextButton(
                                    onPressed: _navigateToLogin,
                                    child: Text(
                                      localization.translate('login'),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        decoration: TextDecoration.underline,
                                        decorationColor:
                                            theme.colorScheme.primary,
                                      ),
                                      textAlign: TextAlign.start,
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: size.height * 0.02),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Bottom curved section
                    ClipPath(
                      clipper: CurvedClipper(),
                      child: Container(
                        width: size.width,
                        height: size.height * 0.15,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
