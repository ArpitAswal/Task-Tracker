import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/core/utils/extensions/widget_extensions.dart';
import 'package:task_tracker/presentation/screens/task/widgets/task_filter_bar.dart';
import 'package:task_tracker/presentation/screens/task/widgets/tasklist_widget.dart';

import '../../providers/task_provider.dart';

/// Home Tasks tab screen rendering Pending and Completed task lists,
/// adaptive tab controls, and an active filter strip.
class TaskTabView extends StatefulWidget {
  const TaskTabView({super.key, required this.tabController});

  final TabController tabController;

  @override
  State<TaskTabView> createState() => _TaskTabViewState();
}

class _TaskTabViewState extends State<TaskTabView> {
  @override
  void initState() {
    super.initState();
    widget.tabController.addListener(_handleTabSelection);
  }

  /// Syncs swipe/tab gestures back to [TaskProvider] once tab animation settles.
  void _handleTabSelection() {
    if (widget.tabController.indexIsChanging) return;
    final provider = Provider.of<TaskProvider>(context, listen: false);
    if (provider.tabviewIndex != widget.tabController.index) {
      provider.setTabViewIndex(widget.tabController.index);
    }
  }

  @override
  void dispose() {
    widget.tabController.removeListener(_handleTabSelection);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isShort = context.isShortViewport;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      body: Column(
        children: [
          // Top Pending / Completed selector row — observes only tabviewIndex.
          Padding(
            padding: EdgeInsets.only(
              top: isShort ? 4 : 8,
              bottom: isShort ? 2 : 4,
            ),
            child: _AdaptiveTabSelectorBar(tabController: widget.tabController),
          ),

          // Dynamic active filter chips — collapses to 0dp when inactive.
          Selector<TaskProvider, bool>(
            selector: (_, provider) => provider.tabviewIndex == 1,
            builder: (_, isCompletedTab, __) {
              return ActiveFilterStrip(isCompletedTab: isCompletedTab);
            },
          ),

          // Reactive tab content for Pending (0) and Completed (1) tasks.
          Expanded(
            child: TabBarView(
              controller: widget.tabController,
              children: const [
                _TaskTabPane(isCompletedTab: false),
                _TaskTabPane(isCompletedTab: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Adaptive Pending / Completed segmented tab buttons constrained cleanly on
/// Medium (`maxWidth: 600`) and Expanded (`maxWidth: 720`) screens.
class _AdaptiveTabSelectorBar extends StatelessWidget {
  final TabController tabController;

  const _AdaptiveTabSelectorBar({required this.tabController});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    // Observe only tabviewIndex so task list updates never rebuild the tab buttons.
    return Selector<TaskProvider, int>(
      selector: (_, provider) => provider.tabviewIndex,
      builder: (context, tabIndex, _) {
        final isCompleted = tabIndex == 1;

        Widget tabControls = Padding(
          padding: EdgeInsets.symmetric(horizontal: context.horizontalPadding),
          child: Row(
            children: [
              Expanded(
                child: context.themedTabButton(
                  label: loc?.translate('pending') ?? 'Pending',
                  isSelected: !isCompleted,
                  onPressed: () {
                    tabController.animateTo(0);
                    context.read<TaskProvider>().setTabViewIndex(0);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: context.themedTabButton(
                  label: loc?.translate('completed') ?? 'Completed',
                  isSelected: isCompleted,
                  onPressed: () {
                    context.read<TaskProvider>().setTabViewIndex(1);
                    tabController.animateTo(1);
                  },
                ),
              ),
            ],
          ),
        );

        // Constrain tab width on Medium / Expanded viewports so buttons don't over-stretch.
        if (context.isMedium || context.isExpanded) {
          tabControls = Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: context.isExpanded ? 720 : 600,
              ),
              child: tabControls,
            ),
          );
        }

        return tabControls;
      },
    );
  }
}

/// Isolated tab pane rendering loading shimmer or filtered task list for one tab.
class _TaskTabPane extends StatelessWidget {
  final bool isCompletedTab;

  const _TaskTabPane({required this.isCompletedTab});

  @override
  Widget build(BuildContext context) {
    // Consumer ensures every in-place task edit/toggle rebuilds card fields immediately.
    return Consumer<TaskProvider>(
      builder: (context, provider, _) {
        if (provider.isInitialLoading) {
          return buildTaskLoadingShimmer(context);
        }

        final tasks = isCompletedTab
            ? provider.filteredCompletedTasks
            : provider.filteredPendingTasks;
        final hasActiveFilter = isCompletedTab
            ? provider.completedFilterState.isActive
            : provider.pendingFilterState.isActive;

        return buildTaskList(
          tasks,
          context,
          isCompletedTab,
          hasActiveFilter: hasActiveFilter,
          onResetFilter: isCompletedTab
              ? provider.clearCompletedFilter
              : provider.clearPendingFilter,
        );
      },
    );
  }
}
