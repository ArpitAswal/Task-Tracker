import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/extensions/context_extension.dart';
import '../../../../data/models/task_filter_state.dart';
import '../../../providers/task_provider.dart';
import 'task_filter_modal.dart';

/// Compact button to trigger the task filter bottom sheet modal.
/// Designed to sit in the top AppBar trailing slot with a 48x48dp touch target.
class FilterTriggerButton extends StatelessWidget {
  final bool isCompletedTab;
  final VoidCallback? onBeforeOpen;

  const FilterTriggerButton({
    super.key,
    required this.isCompletedTab,
    this.onBeforeOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final loc = AppLocalizations.of(context);
    final isTablet = context.isTablet;

    // Observe only the active filter state for the current tab
    return Selector<TaskProvider, ({bool isActive, int activeCount})>(
      selector: (_, provider) {
        final filterState = isCompletedTab
            ? provider.completedFilterState
            : provider.pendingFilterState;
        return (
          isActive: filterState.isActive,
          activeCount: filterState.activeFiltersCount,
        );
      },
      builder: (context, filterMeta, _) {
        final isActive = filterMeta.isActive;
        final activeCount = filterMeta.activeCount;
        final borderRadius = BorderRadius.circular(isTablet ? 16 : 12);

        Widget iconWidget = Icon(
          Icons.tune_rounded,
          size: isTablet ? 28 : 24,
          color: colorScheme.primary,
        );

        if (isActive && activeCount > 0) {
          iconWidget = Badge.count(
            count: activeCount,
            backgroundColor: colorScheme.primary,
            textColor: colorScheme.onSecondary,
            textStyle: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: isTablet ? 11 : 9,
              fontWeight: FontWeight.bold,
            ),
            child: iconWidget,
          );
        }

        return Tooltip(
          message: loc?.translate('filter') ?? 'Filter & Sort',
          child: InkWell(
            borderRadius: borderRadius,
            onTap: () {
              onBeforeOpen?.call();
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab);
            },
            child: SizedBox(
              height: isTablet ? 52 : 48,
              width: isTablet ? 52 : 48,
              child: Center(child: iconWidget),
            ),
          ),
        );
      },
    );
  }
}

/// Dynamic active filter strip displayed below tabs ONLY when filters are active.
///
/// Features:
/// - Inactive: Completely collapses to [SizedBox.shrink] (0 height, zero clutter).
/// - Active: Sleek horizontal row of primary-colored chips with single-tap dismissal (✕)
///   and instant bottom-sheet editing.
class ActiveFilterStrip extends StatelessWidget {
  final bool isCompletedTab;

  const ActiveFilterStrip({super.key, required this.isCompletedTab});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final provider = context.watch<TaskProvider>();

    final filterState = isCompletedTab
        ? provider.completedFilterState
        : provider.pendingFilterState;

    // Zero clutter when no filters applied
    if (!filterState.isActive) {
      return const SizedBox.shrink();
    }

    final activeChips = <Widget>[];

    // 1. Priority Chips
    for (final p in filterState.selectedPriorities) {
      activeChips.add(
        _ActiveFilterChip(
          label:
              loc?.translate('priority${p.name.capitalize()}') ??
              p.name.capitalize(),
          onDeleted: () =>
              provider.removeFilterPriority(p, isCompletedTab: isCompletedTab),
          onTap: () =>
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab),
        ),
      );
    }

    // 2. Category Chips
    for (final c in filterState.selectedCategories) {
      activeChips.add(
        _ActiveFilterChip(
          label: loc?.translate(c.name.toLowerCase()) ?? c.name.capitalize(),
          onDeleted: () =>
              provider.removeFilterCategory(c, isCompletedTab: isCompletedTab),
          onTap: () =>
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab),
        ),
      );
    }

    // 3. Date Preset Chip (Pending tab only)
    if (!isCompletedTab && filterState.datePreset != DateFilterPreset.all) {
      activeChips.add(
        _ActiveFilterChip(
          label: _getDateLabel(loc, filterState, isCompletedTab),
          onDeleted: () =>
              provider.resetFilterDate(isCompletedTab: isCompletedTab),
          onTap: () =>
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab),
        ),
      );
    }

    // 4. Time Status Chip (Completed Tab)
    if (isCompletedTab && filterState.timeStatus != CompletionTimeStatus.all) {
      activeChips.add(
        _ActiveFilterChip(
          label: _getTimeStatusLabel(loc, filterState),
          onDeleted: () =>
              provider.resetFilterTimeStatus(isCompletedTab: isCompletedTab),
          onTap: () =>
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab),
        ),
      );
    }

    // 5. Sort By Chip (Pending tab only, when explicitly selected)
    if (!isCompletedTab && filterState.sortBy != null) {
      activeChips.add(
        _ActiveFilterChip(
          label: loc?.translate('sort_due_date') ?? 'Due Date',
          onDeleted: () =>
              provider.resetFilterSort(isCompletedTab: isCompletedTab),
          onTap: () =>
              TaskFilterModal.show(context, isCompletedTab: isCompletedTab),
        ),
      );
    }

    // 6. Clear All Button
    activeChips.add(
      _ClearAllChip(
        label: loc?.translate('clear_all') ?? 'Clear All',
        onTap: () {
          if (isCompletedTab) {
            provider.clearCompletedFilter();
          } else {
            provider.clearPendingFilter();
          }
        },
      ),
    );

    Widget content = SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: context.horizontalPadding),
        itemCount: activeChips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) => activeChips[index],
      ),
    );

    // Apply viewport constraints for tablet / desktop
    if (context.isMedium) {
      content = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: content,
        ),
      );
    } else if (context.isExpanded) {
      content = Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: content,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: content,
    );
  }

  String _getDateLabel(
    AppLocalizations? loc,
    TaskFilterState state,
    bool isCompleted,
  ) {
    switch (state.datePreset) {
      case DateFilterPreset.today:
        return loc?.translate('today') ?? 'Today';
      case DateFilterPreset.thisWeek:
        return loc?.translate('this_week') ?? 'This Week';
      case DateFilterPreset.thisMonth:
        return loc?.translate('this_month') ?? 'This Month';
      case DateFilterPreset.custom:
        if (state.customDateRange != null) {
          final start = DateFormat(
            'MM/dd',
          ).format(state.customDateRange!.start);
          final end = DateFormat('MM/dd').format(state.customDateRange!.end);
          return '$start-$end';
        }
        return loc?.translate('custom') ?? 'Custom';
      case DateFilterPreset.all:
        return isCompleted
            ? (loc?.translate('finished_date') ?? 'Date')
            : (loc?.translate('created_date') ?? 'Date');
    }
  }

  String _getTimeStatusLabel(AppLocalizations? loc, TaskFilterState state) {
    switch (state.timeStatus) {
      case CompletionTimeStatus.onTime:
        return loc?.translate('on_time') ?? 'On-Time';
      case CompletionTimeStatus.overdue:
        return loc?.translate('overdue') ?? 'Overdue';
      case CompletionTimeStatus.all:
        return loc?.translate('time_status') ?? 'Status';
    }
  }
}

/// Backwards-compatible alias for existing screen references
class TaskFilterBar extends StatelessWidget {
  final bool isCompletedTab;

  const TaskFilterBar({super.key, required this.isCompletedTab});

  @override
  Widget build(BuildContext context) {
    return ActiveFilterStrip(isCompletedTab: isCompletedTab);
  }
}

/// Single active filter chip with instant tap-to-delete and tap-to-edit
class _ActiveFilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onDeleted;
  final VoidCallback onTap;

  const _ActiveFilterChip({
    required this.label,
    required this.onDeleted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Material(
        color: colorScheme.primary.withValues(alpha: 0.1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.primary.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.only(
              left: 10,
              right: 4,
              top: 4,
              bottom: 4,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style:
                      (context.isCompact
                              ? theme.textTheme.labelMedium
                              : theme.textTheme.labelLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colorScheme.primary,
                          ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onDeleted,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: colorScheme.primary,
                    ),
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

/// Clear All active filters chip
class _ClearAllChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _ClearAllChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: Material(
        color: colorScheme.error.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: colorScheme.error.withValues(alpha: 0.3),
            width: 1.0,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.restart_alt_rounded,
                  size: 14,
                  color: colorScheme.error,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style:
                      (context.isCompact
                              ? theme.textTheme.labelMedium
                              : theme.textTheme.labelLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.error,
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

extension _StringExt on String {
  String capitalize() {
    if (isEmpty) return '';
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
