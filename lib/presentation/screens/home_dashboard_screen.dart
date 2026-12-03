import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slider_drawer/flutter_slider_drawer.dart';
import 'package:popup_card/popup_card.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/services/notification_service.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/presentation/screens/profile/profile_screen.dart';
import 'package:task_tracker/presentation/screens/setting/setting_screen.dart';
import 'package:task_tracker/presentation/screens/task/task_screen.dart';
import 'package:task_tracker/presentation/screens/task/widgets/slider_widget.dart';
import 'package:task_tracker/presentation/screens/task/widgets/task_filter_bar.dart';
import 'package:task_tracker/presentation/screens/task/widgets/task_popup_widget.dart';
import 'package:task_tracker/presentation/screens/leaderboard/leaderboard_screen.dart';

import '../providers/auth_provider.dart';
import '../providers/task_provider.dart';

class HomeDashboardView extends StatefulWidget {
  const HomeDashboardView({super.key});

  @override
  State<HomeDashboardView> createState() => _HomeDashboardViewState();
}

class _HomeDashboardViewState extends State<HomeDashboardView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final GlobalKey<SliderDrawerState> _dKey = GlobalKey<SliderDrawerState>();

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;
  late TabController _tabCnt;
  late TaskProvider _taskProvider;
  late AuthProvider _authProvider;
  late AppLocalizations? _localizations;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabCnt = TabController(length: 2, vsync: this);
    _taskProvider = context.read<TaskProvider>();
    _authProvider = context.read<AuthProvider>();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    _fadeController.forward(from: 0.0);

    // Wire streak callback: when a task is completed, update the user's streak
    _taskProvider.onTaskCompleted = () {
      _authProvider.updateStreak();
    };

    // Wire streak callback: reverse streak if no other tasks remain completed today
    _taskProvider.onTaskIncomplete = (hasOtherTasks) {
      _authProvider.decrementStreakIfNoOtherTasksToday(hasOtherTasks);
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeController.dispose();
    _tabCnt.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _authProvider.checkStreakDecay();
      // If user enabled OS notification permissions while away in Settings,
      // recover and reschedule reminders for existing pending tasks.
      NotificationService.syncPermissionAndRescheduleOnResume(
        tasks: _taskProvider.tasks,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldExit = await context.showExitDialog();
        if (shouldExit == true && context.mounted) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: SliderDrawer(
            isDraggable: false,
            key: _dKey,
            animationDuration: 600,
            sliderOpenSize: (context.isTablet)
                ? context.screenWidth * 0.7
                : context.screenWidth * 0.75,
            backgroundColor: theme.scaffoldBackgroundColor,
            appBar: SliderAppBar(
              config: SliderAppBarConfig(
                backgroundColor: theme.scaffoldBackgroundColor,
                title: Center(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _taskProvider.drawerIndex,
                    builder: (context, index, child) {
                      return FadeTransition(
                        opacity: _fadeAnimation,
                        child: Text(
                          _getTitle(index, _localizations),
                          style:
                              (context.isCompact
                                      ? theme.textTheme.titleLarge
                                      : theme.textTheme.headlineSmall)
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
                  ),
                ),
                drawerIconColor: theme.colorScheme.primary,
                drawerIconSize: (context.isTablet) ? 38 : 28,
                // Show task filter button only on Task Tracker tab (index 0);
                // keep symmetric width on other tabs so titles remain centered.
                trailing: ValueListenableBuilder<int>(
                  valueListenable: _taskProvider.drawerIndex,
                  builder: (context, index, _) {
                    if (index != 0) {
                      return const SizedBox(width: 48);
                    }
                    return Selector<TaskProvider, bool>(
                      selector: (_, provider) => provider.tabviewIndex == 1,
                      builder: (context, isCompletedTab, _) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: FilterTriggerButton(
                            isCompletedTab: isCompletedTab,
                            onBeforeOpen: () {
                              if (_dKey.currentState?.isDrawerOpen ?? false) {
                                _dKey.currentState?.closeSlider();
                              }
                            },
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
            slider: MySlider(
              onItemSelected: (index) {
                _taskProvider.drawerIndex.value = index;
                _dKey.currentState!.closeSlider();
              },
            ),
            child: ValueListenableBuilder<int>(
              valueListenable: _taskProvider.drawerIndex,
              builder: (context, index, child) {
                return FadeTransition(
                  opacity: _fadeAnimation,
                  child: _getScreen(index),
                );
              },
            ),
          ),
        ),
        // FAB only visible on Home (index 0) — using ValueListenableBuilder
        // to avoid wrapping the entire Scaffold in Consumer<TaskProvider>
        floatingActionButton: ValueListenableBuilder<int>(
          valueListenable: _taskProvider.drawerIndex,
          builder: (context, index, _) {
            if (index != 0) return const SizedBox.shrink();
            return PopupItemLauncher(
              tag: "TaskCard",
              popUp: PopUpItem(
                tag: "TaskCard",
                color: theme.scaffoldBackgroundColor,
                padding: EdgeInsets.zero,
                elevation: 8.0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24.0),
                  side: BorderSide(
                    color: theme.colorScheme.secondary,
                    width: 2.0,
                  ),
                ),
                // Constrain popup width on tablet/desktop and bound height for short screens.
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: context.isCompact ? double.infinity : 540,
                    maxHeight: context.screenHeight * 0.85,
                  ),
                  child: AddTaskSheet(
                    provider: _taskProvider,
                    popupTitle: _localizations?.translate("add_task") ?? "",
                  ),
                ),
              ),
              child: CircleAvatar(
                foregroundColor: theme.colorScheme.onSecondary,
                radius: (context.isTablet) ? 32 : 24,
                child: Icon(
                  Icons.add_task_outlined,
                  size: (context.isTablet) ? 40 : 32,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _getScreen(int index) {
    switch (index) {
      case 0:
        return TaskTabView(tabController: _tabCnt);
      case 1:
        return const ProfileScreen();
      case 2:
        return const LeaderboardScreen();
      case 3:
        return const SettingScreen();
      default:
        return const SizedBox();
    }
  }

  String _getTitle(int index, AppLocalizations? localizations) {
    switch (index) {
      case 0:
        return localizations?.taskScreen ?? "Task Tracker";
      case 1:
        return localizations?.profileScreen ?? "User Profile";
      case 2:
        return localizations?.translate('leaderboard') ?? "Leaderboard";
      case 3:
        return localizations?.settingScreen ?? "App Settings";
      default:
        return localizations?.defaultScreen ?? "Invalid Screen";
    }
  }
}
