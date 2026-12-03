import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/utils/extensions/context_extension.dart';
import '../../../core/utils/extensions/widget_extensions.dart';
import '../../../data/models/onboarding_model.dart';
import 'onboarding_page.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController =
      PageController(); // A page controller lets you manipulate which page is visible in a PageView
  int _currentPage = 0; // Track the current page index

  // Onboarding data
  List<OnboardingModel> get _onboardingPages => [
    OnboardingModel(
      image: AppConstants.onboardingFirst,
      title:
          AppLocalizations.of(context)?.translate('onboarding_first_title') ??
          '',
      description:
          AppLocalizations.of(
            context,
          )?.translate('onboarding_first_description') ??
          '',
    ),
    OnboardingModel(
      image: AppConstants.onboardingSecond,
      title:
          AppLocalizations.of(context)?.translate('onboarding_second_title') ??
          '',
      description:
          AppLocalizations.of(
            context,
          )?.translate('onboarding_second_description') ??
          '',
    ),
    OnboardingModel(
      image: AppConstants.onboardingThird,
      title:
          AppLocalizations.of(context)?.translate('onboarding_third_title') ??
          '',
      description:
          AppLocalizations.of(
            context,
          )?.translate('onboarding_third_description') ??
          '',
    ),
    // Add more onboarding pages here in the future
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int page) {
    setState(() {
      _currentPage = page;
    });
  }

  Future<void> _completeOnboarding() async {
    // Save that onboarding is completed
    await StorageService().saveBool(StorageKeys.onboardingCompleted, true);

    if (!mounted) return;

    // Navigate to home screen
    AppRoutes.navigateAndReplace(context, AppRoutes.login);
  }

  void _skipOnboarding() {
    _completeOnboarding();
  }

  void _nextPage() {
    if (_currentPage < _onboardingPages.length - 1) {
      _pageController.nextPage(
        // Animate to the next page
        duration: AppConstants.mediumDuration,
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final localization = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isLastPage = _currentPage == _onboardingPages.length - 1;
    final isShort = context.isShortViewport;
    final isCompact = context.isCompact;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: context.isExpanded
                  ? 960
                  : (context.isMedium ? 640 : double.infinity),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.horizontalPadding * 0.5,
              ),
              child: Column(
                children: [
                  // Skip button with M3 label/title typography and 48dp minimum touch target
                  Align(
                    alignment: Alignment.topRight,
                    child: TextButton(
                      onPressed: _skipOnboarding,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: Text(
                        localization.translate('skip'),
                        style:
                            (isCompact
                                    ? theme.textTheme.labelLarge
                                    : theme.textTheme.titleMedium)
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.primary,
                                ),
                      ),
                    ),
                  ),
                  SizedBox(height: isShort ? 4.0 : 12.0),

                  // PageView with onboarding content
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: _onPageChanged,
                      itemCount: _onboardingPages.length,
                      itemBuilder: (context, index) {
                        return OnboardingPage(data: _onboardingPages[index]);
                      },
                    ),
                  ),

                  SizedBox(height: isShort ? 8.0 : 16.0),
                  // Page indicator with theme-aware inactive contrast in both light & dark mode
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: _onboardingPages.length,
                    effect: WormEffect(
                      dotHeight: 10,
                      dotWidth: 10,
                      activeDotColor: theme.colorScheme.primary,
                      dotColor: theme.colorScheme.primary.withValues(
                        alpha: 0.25,
                      ),
                    ),
                    onDotClicked: (index) {
                      _pageController.animateToPage(
                        index,
                        duration: AppConstants.mediumDuration,
                        curve: Curves.easeInOut,
                      );
                    },
                  ),

                  // Continue / Get Started button
                  Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: isShort ? 12.0 : 24.0,
                    ),
                    child: context.themedElevatedButton(
                      label: isLastPage
                          ? localization.letsStart
                          : localization.translate('continue'),
                      onPressed: _nextPage,
                      icon: Icons.arrow_forward,
                      width: isCompact
                          ? (context.screenWidth * 0.65).clamp(200.0, 280.0)
                          : 280.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
