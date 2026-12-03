import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/core/utils/extensions/widget_extensions.dart';
import 'package:task_tracker/core/utils/message_utils.dart';

import 'package:task_tracker/presentation/screens/profile/profile_setup.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/task_provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final AuthProvider _authProvider;

  @override
  void initState() {
    super.initState();
    _authProvider = context.read<AuthProvider>();
    if (_authProvider.userData == null) {
      _showWarningDelayed();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authProvider.checkStreakDecay();
    });
  }

  Future<void> _showWarningDelayed() async {
    await Future.delayed(const Duration(seconds: 1));
    if (mounted) {
      context.showWarningToast(
        _authProvider.errorMessage ?? 'user-profile-error',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        final user = authProvider.userData;
        // Show embedded setup form when user doc is missing or profile is incomplete
        if (user == null || !user.isProfileComplete) {
          return const ProfileSetup(isEditing: false, embeddedInProfile: true);
        }

        // Show adaptive profile display
        return _buildProfileDisplay(context, authProvider);
      },
    );
  }

  Widget _buildProfileDisplay(BuildContext context, AuthProvider authProvider) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final user = authProvider.userData!;
    final isCompact = context.isCompact;
    final isMedium = context.isMedium;
    final isExpanded = context.isExpanded;
    final isShort = context.isShortViewport;

    final double avatarSize = isExpanded
        ? 112.0
        : (isMedium ? 104.0 : (isShort ? 76.0 : 88.0));

    return Scaffold(
      body: SafeArea(
        child: isExpanded
            ? _buildExpandedLayout(
                context,
                theme,
                user,
                loc,
                avatarSize: avatarSize,
              )
            : _buildSingleColumnLayout(
                context,
                theme,
                user,
                loc,
                isCompact: isCompact,
                isShort: isShort,
                avatarSize: avatarSize,
              ),
      ),
    );
  }

  /// Expanded (>840dp width & >550dp height): 2-pane tablet/desktop split layout
  /// keeping profile identity + actions on the left and live streaks + stats on the right.
  Widget _buildExpandedLayout(
    BuildContext context,
    ThemeData theme,
    UserModel user,
    AppLocalizations? loc, {
    required double avatarSize,
  }) {
    final isDark = context.isDarkMode;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Pane: Identity card (Header + Details + Profile Actions)
              Expanded(
                flex: 5,
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCardBackground
                              : AppColors.lightCardBackground,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildHeader(
                              context,
                              theme,
                              user,
                              loc,
                              avatarSize: avatarSize,
                            ),
                            if (_hasAnyProfileInfo(user)) ...[
                              const SizedBox(height: 20),
                              Divider(
                                color: isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorder,
                              ),
                              const SizedBox(height: 16),
                              _buildInfoSection(theme, user, loc),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildActionButtons(context, loc),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 28),
              // Right Pane: Streak summary + reactive TaskProvider statistics
              Expanded(
                flex: 7,
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildStreakSection(theme, user, loc),
                      const SizedBox(height: 20),
                      Consumer<TaskProvider>(
                        builder: (context, taskProvider, _) {
                          return _buildStatisticsSection(
                            context,
                            taskProvider,
                            user,
                            theme,
                            loc,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Compact (mobile/short viewport) and Medium (portrait tablet) single-column layout.
  Widget _buildSingleColumnLayout(
    BuildContext context,
    ThemeData theme,
    UserModel user,
    AppLocalizations? loc, {
    required bool isCompact,
    required bool isShort,
    required double avatarSize,
  }) {
    final sectionGap = isShort ? 14.0 : 18.0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: isCompact ? double.infinity : 640,
        ),
        child: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                context.horizontalPadding,
                isShort ? 12 : 20,
                context.horizontalPadding,
                isShort ? 20 : 32,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildHeader(
                    context,
                    theme,
                    user,
                    loc,
                    avatarSize: avatarSize,
                  ),
                  SizedBox(height: sectionGap),
                  if (_hasAnyProfileInfo(user)) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4.0),
                      child: _buildInfoSection(theme, user, loc),
                    ),
                    SizedBox(height: sectionGap),
                  ],
                  _buildStreakSection(theme, user, loc),
                  SizedBox(height: sectionGap),
                  Consumer<TaskProvider>(
                    builder: (context, taskProvider, _) {
                      return _buildStatisticsSection(
                        context,
                        taskProvider,
                        user,
                        theme,
                        loc,
                      );
                    },
                  ),
                  SizedBox(height: isShort ? 20 : 28),
                  _buildActionButtons(context, loc),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _hasAnyProfileInfo(UserModel user) {
    return (user.gender != null && user.gender!.isNotEmpty) ||
        user.age != null ||
        (user.location != null && user.location!.trim().isNotEmpty);
  }

  Widget _buildActionButtons(BuildContext context, AppLocalizations? loc) {
    final double buttonHeight = context.isCompact ? 48.0 : 54.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        context.themedOutlinedButton(
          label: loc?.translate('edit_profile') ?? 'Edit Profile',
          icon: Icons.edit_outlined,
          height: buttonHeight,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ProfileSetup(isEditing: true),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        context.themedDangerButton(
          label: loc?.translate('sign_out') ?? 'Sign Out',
          icon: Icons.logout_rounded,
          height: buttonHeight,
          onPressed: () async {
            await _authProvider.logout();
            if (context.mounted) {
              context.read<TaskProvider>().reset();
              AppRoutes.navigateAndRemoveUntil(context, AppRoutes.login);
            }
          },
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ThemeData theme,
    UserModel user,
    AppLocalizations? loc, {
    required double avatarSize,
  }) {
    // Use active widget tree locale so Member since format updates dynamically with LocaleProvider
    final localeCode = Localizations.localeOf(context).languageCode;
    final dateStr = DateFormat(
      'd MMMM yyyy',
      localeCode,
    ).format(user.createdAt);
    final memberLabel = loc?.translate('member_since') ?? 'Member since';
    final memberText = localeCode == 'hi'
        ? '$dateStr $memberLabel'
        : '$memberLabel $dateStr';
    final displayTitle =
        (user.displayName != null && user.displayName!.trim().isNotEmpty)
        ? user.displayName!.trim()
        : (user.firstName ?? '');

    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: avatarSize,
          height: avatarSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: (context.isDarkMode)
                  ? [
                      theme.colorScheme.primary,
                      theme.colorScheme.secondary.withValues(alpha: 0.4),
                    ]
                  : [
                      theme.colorScheme.primary.withValues(alpha: 0.15),
                      theme.colorScheme.secondary.withValues(alpha: 0.15),
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: (context.isDarkMode)
                  ? theme.colorScheme.onPrimary
                  : theme.colorScheme.primary.withValues(alpha: 0.3),
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.colorScheme.primary.withValues(alpha: 0.15),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipOval(
            child: user.hasProfilePhoto
                ? _buildProfileImage(user.photoUrl!, avatarSize)
                : Center(
                    child: Text(
                      user.initials,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontSize: avatarSize * 0.36,
                        fontWeight: FontWeight.w600,
                        color: (context.isDarkMode)
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Display Name scaled cleanly across M3 Headline tokens by breakpoint
              Text(
                displayTitle,
                style:
                    (context.isExpanded
                            ? theme.textTheme.headlineLarge
                            : (context.isMedium
                                  ? theme.textTheme.headlineMedium
                                  : theme.textTheme.headlineSmall))
                        ?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              // Email
              Text(
                user.email,
                style:
                    (context.isCompact
                            ? theme.textTheme.bodyMedium
                            : theme.textTheme.titleSmall)
                        ?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurface.withValues(
                            alpha: 0.72,
                          ),
                        ),
                textAlign: TextAlign.start,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Account Created Date
              Text(
                memberText,
                style:
                    (context.isCompact
                            ? theme.textTheme.bodySmall
                            : theme.textTheme.bodyMedium)
                        ?.copyWith(color: theme.colorScheme.primary),
                textAlign: TextAlign.start,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Renders profile photo cleanly at [size] whether stored as URL or Base64 string.
  Widget _buildProfileImage(String photoData, double size) {
    if (photoData.startsWith('http://') || photoData.startsWith('https://')) {
      return Image.network(
        photoData,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) =>
            Icon(Icons.person, size: size * 0.45, color: AppColors.grey),
      );
    }
    try {
      final bytes = base64Decode(photoData);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) =>
            Icon(Icons.person, size: size * 0.45, color: AppColors.grey),
      );
    } catch (_) {
      return Image.network(
        photoData,
        fit: BoxFit.cover,
        width: size,
        height: size,
        errorBuilder: (_, __, ___) =>
            Icon(Icons.person, size: size * 0.45, color: AppColors.grey),
      );
    }
  }

  // ============================================================================
  // 🔥 STREAK SECTION
  // ============================================================================

  Widget _buildStreakSection(
    ThemeData theme,
    UserModel user,
    AppLocalizations? loc,
  ) {
    final currentStreak = user.currentStreak;
    final longestStreak = user.longestStreak;
    final isCompact = context.isCompact;
    final isShort = context.isShortViewport;
    final double badgeSize = context.isExpanded ? 60 : (isCompact ? 46 : 54);
    final double iconSize = context.isExpanded ? 32 : (isCompact ? 24 : 28);

    String dayLabel(int count) => count <= 1
        ? (loc?.translate('day_streak') ?? 'day')
        : (loc?.translate('days_streak') ?? 'days');

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: (context.isDarkMode)
              ? [
                  AppColors.currentStreak.withValues(alpha: 0.24),
                  AppColors.longestStreak.withValues(alpha: 0.18),
                ]
              : [
                  AppColors.currentStreak.withValues(alpha: 0.08),
                  AppColors.longestStreak.withValues(alpha: 0.05),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 24,
        vertical: isShort ? 14 : (isCompact ? 18 : 24),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            // Current streak
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.currentStreakDark,
                          AppColors.currentStreak,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.currentStreak.withValues(alpha: 0.3),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.local_fire_department_rounded,
                      color: Colors.white,
                      size: iconSize,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$currentStreak ${dayLabel(currentStreak)}',
                      style:
                          (isCompact
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.headlineMedium)
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.currentStreak,
                              ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loc?.translate('current_streak') ?? 'Current Streak',
                    style:
                        (isCompact
                                ? theme.textTheme.bodySmall
                                : theme.textTheme.bodyMedium)
                            ?.copyWith(fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),

            // Divider sized cleanly inside IntrinsicHeight
            VerticalDivider(
              width: 24,
              thickness: 1.5,
              indent: 8,
              endIndent: 8,
              color: Colors.deepOrange.withValues(
                alpha: (context.isDarkMode) ? 0.55 : 0.28,
              ),
            ),

            // Longest streak
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          AppColors.longestStreak,
                          AppColors.longestStreakDark,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.longestStreak.withValues(alpha: 0.3),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.emoji_events_rounded,
                      color: Colors.white,
                      size: iconSize,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$longestStreak ${dayLabel(longestStreak)}',
                      style:
                          (isCompact
                                  ? theme.textTheme.headlineSmall
                                  : theme.textTheme.headlineMedium)
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.longestStreak,
                              ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    loc?.translate('longest_streak') ?? 'Longest Streak',
                    style:
                        (isCompact
                                ? theme.textTheme.bodySmall
                                : theme.textTheme.bodyMedium)
                            ?.copyWith(fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoSection(
    ThemeData theme,
    UserModel user,
    AppLocalizations? loc,
  ) {
    final infoItems = <_InfoItem>[];

    if (user.gender != null && user.gender!.isNotEmpty) {
      String genderLabel;
      switch (user.gender) {
        case 'male':
          genderLabel = loc?.translate('male') ?? 'Male';
          break;
        case 'female':
          genderLabel = loc?.translate('female') ?? 'Female';
          break;
        case 'other':
          genderLabel = loc?.translate('other_gender') ?? 'Other';
          break;
        case 'prefer_not_to_say':
          genderLabel =
              loc?.translate('prefer_not_to_say') ?? 'Prefer not to say';
          break;
        default:
          genderLabel = user.gender!;
      }
      infoItems.add(
        _InfoItem(
          icon: Icons.wc_rounded,
          label: loc?.translate('gender') ?? 'Gender',
          value: genderLabel,
        ),
      );
    }

    if (user.age != null) {
      infoItems.add(
        _InfoItem(
          icon: Icons.cake_outlined,
          label: loc?.translate('age') ?? 'Age',
          value: '${user.age}',
        ),
      );
    }

    if (user.location != null && user.location!.trim().isNotEmpty) {
      infoItems.add(
        _InfoItem(
          icon: Icons.location_on_outlined,
          label: loc?.translate('location') ?? 'Location',
          // Display free-text location verbatim instead of lowercasing/translating it
          value: user.location!.trim(),
        ),
      );
    }

    if (infoItems.isEmpty) return const SizedBox.shrink();

    final isCompact = context.isCompact;
    final double iconBoxSize = isCompact ? 42 : 48;
    final double iconSize = isCompact ? 20 : 24;

    return Wrap(
      runSpacing: 14.0,
      spacing: 24.0,
      alignment: WrapAlignment.start,
      children: infoItems.map((item) {
        return ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isCompact ? 260 : 280),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: iconBoxSize,
                height: iconBoxSize,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(
                  item.icon,
                  size: iconSize,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      item.value,
                      style:
                          (isCompact
                                  ? theme.textTheme.bodyLarge
                                  : theme.textTheme.titleMedium)
                              ?.copyWith(fontWeight: FontWeight.w600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildStatisticsSection(
    BuildContext context,
    TaskProvider taskProvider,
    UserModel user,
    ThemeData theme,
    AppLocalizations? loc,
  ) {
    final isCompact = context.isCompact;
    final double spacing = isCompact ? 12 : 16;
    final double headerBoxSize = isCompact ? 40 : 44;

    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16)),
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 4 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: headerBoxSize,
                height: headerBoxSize,
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.bar_chart_rounded,
                  size: isCompact ? 22 : 24,
                  color: AppColors.info,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                loc?.translate('statistics') ?? 'Statistics',
                style:
                    (isCompact
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.titleLarge)
                        ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          SizedBox(height: isCompact ? 14 : 18),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  loc?.translate('total_tasks') ?? 'Total',
                  taskProvider.tasks.length.toString(),
                  AppColors.warning,
                  theme,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildStatItem(
                  loc?.translate('pending_label') ?? 'Pending',
                  taskProvider.pendingTasks.length.toString(),
                  AppColors.error,
                  theme,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  loc?.translate('completed_label') ?? 'Completed',
                  taskProvider.completedTasks.length.toString(),
                  AppColors.success,
                  theme,
                ),
              ),
              SizedBox(width: spacing),
              Expanded(
                child: _buildStatItem(
                  loc?.translate('lifetime_completed') ?? 'Lifetime Completed',
                  user.completedTasksCount.toString(),
                  AppColors.info,
                  theme,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    Color color,
    ThemeData theme,
  ) {
    final isShort = context.isShortViewport;
    final double vPad = context.isExpanded
        ? 28
        : (context.isMedium ? 24 : (isShort ? 16 : 22));

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: vPad),
      decoration: BoxDecoration(
        color: color.withValues(alpha: (context.isDarkMode ? 0.2 : 0.06)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: (context.isDarkMode) ? 0.8 : 0.2),
        ),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style:
                  (context.isCompact
                          ? theme.textTheme.headlineSmall
                          : theme.textTheme.headlineMedium)
                      ?.copyWith(fontWeight: FontWeight.bold, color: color),
            ),
          ),
          SizedBox(height: context.isCompact ? 6 : 10),
          Text(
            label,
            style:
                (context.isCompact
                        ? theme.textTheme.bodyMedium
                        : theme.textTheme.bodyLarge)
                    ?.copyWith(color: color, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Helper class for info section items
class _InfoItem {
  final IconData icon;
  final String label;
  final String value;

  _InfoItem({required this.icon, required this.label, required this.value});
}
