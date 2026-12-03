import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/core/utils/extensions/widget_extensions.dart';
import 'package:task_tracker/data/models/image_data.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/app_image.dart';
import '../../widgets/common/custom_shimmer_widget.dart';
import '../../../core/utils/message_utils.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  final ScrollController _scrollController = ScrollController();

  final TextEditingController _startIdxController = TextEditingController();
  final TextEditingController _endIdxController = TextEditingController();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AuthProvider>().initLeaderboard();
    });
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_isSearching) return;

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 50) {
      final auth = context.read<AuthProvider>();
      if (auth.hasMoreLeaderboard && !auth.isLoadingMoreLeaderboard) {
        auth.loadMoreLeaderboardUsers();
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _startIdxController.dispose();
    _endIdxController.dispose();
    super.dispose();
  }

  void _performSearch() {
    FocusScope.of(context).unfocus();
    final start = int.tryParse(_startIdxController.text.trim());
    final end = int.tryParse(_endIdxController.text.trim());

    if (start != null && end != null && start > 0 && end >= start) {
      setState(() {
        _isSearching = true;
      });
    } else {
      context.showErrorToast("Invalid search rank indices.");
    }
  }

  void _clearSearch() {
    FocusScope.of(context).unfocus();
    _startIdxController.clear();
    _endIdxController.clear();
    setState(() {
      _isSearching = false;
    });
    // Need to wait until list view is rebuilt to attach the controller before jumping
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    final isCompact = context.isCompact;
    final isExpanded = context.isExpanded;
    final isShort = context.isShortViewport;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Expanded (> 840 and height > 550): 2-pane split screen
            if (isExpanded) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 20,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left Pane: Leaderboard Podium / Highlight Card
                    Expanded(
                      flex: 4,
                      child: Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Consumer<AuthProvider>(
                            builder: (context, authProvider, _) {
                              final topUsers = authProvider.leaderboardUsers
                                  .take(3)
                                  .toList();
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.emoji_events_rounded,
                                    size: 64,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    loc?.translate('leaderboard') ??
                                        'Leaderboard',
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Top task achievers',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 24),
                                  if (topUsers.isNotEmpty) ...[
                                    for (int i = 0; i < topUsers.length; i++)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 14,
                                              backgroundColor: i == 0
                                                  ? Colors.amber
                                                  : (i == 1
                                                        ? Colors.grey.shade400
                                                        : Colors
                                                              .brown
                                                              .shade300),
                                              child: Text(
                                                '${i + 1}',
                                                style: theme
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                topUsers[i].fullName ??
                                                    topUsers[i].firstName ??
                                                    '',
                                                style: theme.textTheme.bodyLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            Text(
                                              '${topUsers[i].completedTasksCount} pts',
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                    color: theme
                                                        .colorScheme
                                                        .primary,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 32),
                    // Right Pane: Search bar and list view
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildSearchBar(theme, loc),
                          const SizedBox(height: 12),
                          Expanded(child: _buildLeaderboardContent(theme, loc)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }

            // Medium (600 <= width <= 840) or Compact (width < 600 || height <= 550)
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: isCompact ? double.infinity : 680,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.horizontalPadding,
                    vertical: isShort ? 8 : 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSearchBar(theme, loc),
                      const SizedBox(height: 10),
                      Expanded(child: _buildLeaderboardContent(theme, loc)),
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

  Widget _buildLeaderboardContent(ThemeData theme, AppLocalizations? loc) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        if (authProvider.isLeaderboardLoading) {
          return ListView.builder(
            itemCount: (context.screenWidth > 600 ? 10 : 6),
            itemBuilder: (context, index) => const LeaderboardTileShimmer(),
          );
        }

        final allUsers = authProvider.leaderboardUsers;

        if (allUsers.isEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.horizontalPadding,
              ),
              child: Text(
                loc?.translate('no_users_found') ?? 'No users found.',
                textAlign: TextAlign.center,
                // Use TitleLarge/HeadlineSmall instead of M3 45px displayMedium for empty state messages
                style:
                    (context.isCompact
                            ? theme.textTheme.titleLarge
                            : theme.textTheme.headlineSmall)
                        ?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
              ),
            ),
          );
        }

        List<UserModel> displayUsers = [];
        int startRank = 1;
        final authItemsToShow = authProvider.leaderboardItemsToShow;

        if (_isSearching) {
          final start = int.tryParse(_startIdxController.text.trim()) ?? 1;
          final end = int.tryParse(_endIdxController.text.trim()) ?? 10;
          int actualStart = start > 0 ? start - 1 : 0;
          int actualEnd = end;
          if (actualStart < allUsers.length) {
            if (actualEnd > allUsers.length) {
              actualEnd = allUsers.length;
            }
            displayUsers = allUsers.sublist(actualStart, actualEnd);
            startRank = actualStart + 1;
          } else {
            displayUsers = [];
          }
        } else {
          final takeCount = authItemsToShow > allUsers.length
              ? allUsers.length
              : authItemsToShow;
          displayUsers = allUsers.take(takeCount).toList();
          startRank = 1;
        }

        if (displayUsers.isEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.horizontalPadding,
              ),
              child: Text(
                _isSearching
                    ? loc?.translate('index_not_exist') ??
                          'The searching ranks range does not exist'
                    : loc?.translate('no_users_found') ?? 'No users found.',
                textAlign: TextAlign.center,
                style:
                    (context.isCompact
                            ? theme.textTheme.titleLarge
                            : theme.textTheme.headlineSmall)
                        ?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
              ),
            ),
          );
        }

        return ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 32),
          itemCount:
              displayUsers.length +
              (_isSearching ? 0 : (authProvider.hasMoreLeaderboard ? 1 : 0)),
          itemBuilder: (context, index) {
            if (!_isSearching && index == displayUsers.length) {
              return const Padding(
                padding: EdgeInsets.all(16.0),
                child: Center(child: LeaderboardTileShimmer()),
              );
            }
            final user = displayUsers[index];
            return _buildLeaderboardTile(context, user, startRank + index - 1);
          },
        );
      },
    );
  }

  Widget _buildSearchBar(ThemeData theme, AppLocalizations? loc) {
    return Row(
      children: [
        Expanded(
          child: _buildSearchField(
            _startIdxController,
            loc?.translate('start_rank') ?? 'Start Rank',
            theme,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildSearchField(
            _endIdxController,
            loc?.translate('end_rank') ?? 'End Rank',
            theme,
          ),
        ),
        const SizedBox(width: 8),
        if (_isSearching)
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(Icons.clear, color: theme.colorScheme.error, size: 22),
              onPressed: _clearSearch,
              tooltip: "Clear Search",
            ),
          ),
        if (_isSearching) const SizedBox(width: 8),
        Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            color: (context.isDarkMode)
                ? theme.colorScheme.secondary.withValues(alpha: 0.3)
                : theme.colorScheme.primary.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: IconButton(
            icon: Icon(
              Icons.search,
              color: theme.colorScheme.primary,
              size: 22,
            ),
            onPressed: _performSearch,
            tooltip: "Search Ranks",
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(
    TextEditingController controller,
    String hint,
    ThemeData theme,
  ) {
    return context.themedTextField(
      controller: controller,
      keyboardType: TextInputType.number,
      hint: hint,
    );
  }

  Widget _buildLeaderboardTile(
    BuildContext context,
    UserModel user,
    int index,
  ) {
    final theme = Theme.of(context);
    final double avatarSize = context.isTablet ? 48.0 : 42.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: (theme.brightness == Brightness.dark)
              ? [
                  AppColors.currentStreak.withValues(alpha: 0.5),
                  AppColors.longestStreak.withValues(alpha: 0.7),
                ]
              : [
                  AppColors.longestStreak.withValues(alpha: 0.2),
                  AppColors.currentStreak.withValues(alpha: 0.4),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          /// Rank
          SizedBox(
            width: context.isCompact ? 38 : 44,
            child: Text(
              '#${index + 1}',
              style:
                  (context.isCompact
                          ? theme.textTheme.titleSmall
                          : theme.textTheme.titleMedium)
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: (theme.brightness == Brightness.dark)
                            ? AppColors.currentStreakDark
                            : AppColors.longestStreak,
                      ),
            ),
          ),

          const SizedBox(width: 8),

          /// Avatar
          Container(
            width: avatarSize,
            height: avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.onSecondary,
              border: Border.all(color: theme.colorScheme.primary, width: 2),
            ),
            child: RepaintBoundary(
              child: ClipOval(
                child: Builder(
                  builder: (context) {
                    final decodedBytes = context
                        .read<AuthProvider>()
                        .getDecodedPhoto(user);
                    Widget initialsPlaceholder = Center(
                      child: Text(
                        user.initials,
                        style:
                            (context.isCompact
                                    ? theme.textTheme.titleSmall
                                    : theme.textTheme.titleMedium)
                                ?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                    );

                    if (decodedBytes != null && decodedBytes.isNotEmpty) {
                      return AppImage(
                        image: AppImageData.memory(decodedBytes),
                        fit: BoxFit.cover,
                        placeholderBuilder: (context) => initialsPlaceholder,
                        errorBuilder: (context, error, stackTrace) =>
                            initialsPlaceholder,
                      );
                    } else {
                      return initialsPlaceholder;
                    }
                  },
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          /// Name + Email
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName ?? user.firstName ?? '',
                  style:
                      (context.isCompact
                              ? theme.textTheme.titleMedium
                              : theme.textTheme.titleLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: (context.isDarkMode)
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary,
                          ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.email,
                  style:
                      (context.isCompact
                              ? theme.textTheme.bodySmall
                              : theme.textTheme.bodyMedium)
                          ?.copyWith(
                            color: (context.isDarkMode)
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          /// Score
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: (context.isDarkMode)
                  ? AppColors.longestStreak.withValues(alpha: 0.6)
                  : AppColors.currentStreak.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (context.isDarkMode)
                    ? AppColors.white
                    : AppColors.currentStreak.withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: Text(
              '${user.completedTasksCount}',
              style:
                  (context.isCompact
                          ? theme.textTheme.labelLarge
                          : theme.textTheme.titleSmall)
                      ?.copyWith(
                        color: (context.isDarkMode)
                            ? AppColors.white
                            : AppColors.error,
                        fontWeight: FontWeight.bold,
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
