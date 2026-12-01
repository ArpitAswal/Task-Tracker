import 'package:flutter/material.dart';
import '../../core/constants/enums.dart';
import 'task_model.dart';

/// Completion timing status for completed tasks
enum CompletionTimeStatus { all, onTime, overdue }

/// Date filter presets
enum DateFilterPreset { all, today, thisWeek, thisMonth, custom }

/// Immutable filter criteria state for a task list
class TaskFilterState {
  final Set<TaskPriority> selectedPriorities;
  final Set<TaskCategory> selectedCategories;
  final DateFilterPreset datePreset;
  final DateTimeRange? customDateRange;
  final CompletionTimeStatus timeStatus;
  final String? sortBy;

  const TaskFilterState({
    this.selectedPriorities = const {},
    this.selectedCategories = const {},
    this.datePreset = DateFilterPreset.all,
    this.customDateRange,
    this.timeStatus = CompletionTimeStatus.all,
    this.sortBy,
  });

  /// Check if any filter criterion is active
  bool get isActive =>
      selectedPriorities.isNotEmpty ||
      selectedCategories.isNotEmpty ||
      datePreset != DateFilterPreset.all ||
      timeStatus != CompletionTimeStatus.all ||
      sortBy != null;

  /// Count of active filter facets
  int get activeFilterCount {
    int count = 0;
    if (selectedPriorities.isNotEmpty) count += selectedPriorities.length;
    if (selectedCategories.isNotEmpty) count += selectedCategories.length;
    if (datePreset != DateFilterPreset.all) count += 1;
    if (timeStatus != CompletionTimeStatus.all) count += 1;
    if (sortBy != null) count += 1;
    return count;
  }

  /// Alias for activeFilterCount
  int get activeFiltersCount => activeFilterCount;

  /// Create updated copy
  TaskFilterState copyWith({
    Set<TaskPriority>? selectedPriorities,
    Set<TaskCategory>? selectedCategories,
    DateFilterPreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    CompletionTimeStatus? timeStatus,
    String? sortBy,
    bool clearSortBy = false,
  }) {
    return TaskFilterState(
      selectedPriorities: selectedPriorities ?? this.selectedPriorities,
      selectedCategories: selectedCategories ?? this.selectedCategories,
      datePreset: datePreset ?? this.datePreset,
      customDateRange: clearCustomDateRange
          ? null
          : (customDateRange ?? this.customDateRange),
      timeStatus: timeStatus ?? this.timeStatus,
      sortBy: clearSortBy ? null : (sortBy ?? this.sortBy),
    );
  }

  /// Return clean default state
  TaskFilterState clear() => const TaskFilterState();

  /// Return new state with a specific priority removed
  TaskFilterState removePriority(TaskPriority priority) {
    if (!selectedPriorities.contains(priority)) return this;
    final updated = Set<TaskPriority>.from(selectedPriorities)
      ..remove(priority);
    return copyWith(selectedPriorities: updated);
  }

  /// Return new state with a specific category removed
  TaskFilterState removeCategory(TaskCategory category) {
    if (!selectedCategories.contains(category)) return this;
    final updated = Set<TaskCategory>.from(selectedCategories)
      ..remove(category);
    return copyWith(selectedCategories: updated);
  }

  /// Return new state with date filter reset to all
  TaskFilterState resetDatePreset() {
    return copyWith(
      datePreset: DateFilterPreset.all,
      clearCustomDateRange: true,
    );
  }

  /// Return new state with completion time status reset to all
  TaskFilterState resetTimeStatus() {
    return copyWith(timeStatus: CompletionTimeStatus.all);
  }

  /// Return new state with sortBy cleared
  TaskFilterState resetSortBy() {
    return copyWith(clearSortBy: true);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TaskFilterState) return false;
    return _setEquals(selectedPriorities, other.selectedPriorities) &&
        _setEquals(selectedCategories, other.selectedCategories) &&
        datePreset == other.datePreset &&
        customDateRange == other.customDateRange &&
        timeStatus == other.timeStatus &&
        sortBy == other.sortBy;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(selectedPriorities),
    Object.hashAll(selectedCategories),
    datePreset,
    customDateRange,
    timeStatus,
    sortBy,
  );

  static bool _setEquals<T>(Set<T> a, Set<T> b) {
    if (a.length != b.length) return false;
    return a.containsAll(b);
  }
}

/// Checks if [date] matches [preset] relative to [now]
bool isDateMatchingPreset(
  DateTime date,
  DateFilterPreset preset,
  DateTimeRange? customRange,
  DateTime now,
) {
  switch (preset) {
    case DateFilterPreset.all:
      return true;
    case DateFilterPreset.today:
      return date.year == now.year &&
          date.month == now.month &&
          date.day == now.day;
    case DateFilterPreset.thisWeek:
      final weekday = now.weekday; // 1 = Monday, 7 = Sunday
      final startOfWeek = DateTime(
        now.year,
        now.month,
        now.day,
      ).subtract(Duration(days: weekday - 1));
      final endOfWeek = startOfWeek
          .add(const Duration(days: 7))
          .subtract(const Duration(microseconds: 1));
      return (date.isAfter(startOfWeek) ||
              date.isAtSameMomentAs(startOfWeek)) &&
          (date.isBefore(endOfWeek) || date.isAtSameMomentAs(endOfWeek));
    case DateFilterPreset.thisMonth:
      return date.year == now.year && date.month == now.month;
    case DateFilterPreset.custom:
      if (customRange == null) return true;
      final start = DateTime(
        customRange.start.year,
        customRange.start.month,
        customRange.start.day,
      );
      final end = DateTime(
        customRange.end.year,
        customRange.end.month,
        customRange.end.day,
        23,
        59,
        59,
        999,
      );
      return (date.isAfter(start) || date.isAtSameMomentAs(start)) &&
          (date.isBefore(end) || date.isAtSameMomentAs(end));
  }
}

/// Pure filtering function according to the Strict Filter (Case 1) paradigm
List<TaskModel> applyTaskFilter(
  List<TaskModel> tasks,
  TaskFilterState filter, {
  required bool isCompletedTab,
  DateTime? referenceNow,
}) {
  if (!filter.isActive) return tasks;
  final now = referenceNow ?? DateTime.now();

  return tasks.where((task) {
    // 1. Priority filter
    if (filter.selectedPriorities.isNotEmpty &&
        !filter.selectedPriorities.contains(task.priority)) {
      return false;
    }

    // 2. Category filter
    if (filter.selectedCategories.isNotEmpty &&
        !filter.selectedCategories.contains(task.category)) {
      return false;
    }

    // 3. Date evaluation:
    // Pending tab evaluates STRICTLY against task.createdAt
    // Complete tab evaluates against finished date (completedAt ?? updatedAt ?? endDate)
    if (filter.datePreset != DateFilterPreset.all) {
      final DateTime targetDate = isCompletedTab
          ? (task.completedAt ?? task.updatedAt ?? task.endDate)
          : task.createdAt;

      if (!isDateMatchingPreset(
        targetDate,
        filter.datePreset,
        filter.customDateRange,
        now,
      )) {
        return false;
      }
    }

    // 4. Time status evaluation (Complete tab only)
    if (isCompletedTab && filter.timeStatus != CompletionTimeStatus.all) {
      final finishedDate = task.completedAt ?? task.updatedAt ?? task.endDate;
      final isOverdue = finishedDate.isAfter(task.endDate);

      if (filter.timeStatus == CompletionTimeStatus.onTime && isOverdue) {
        return false;
      }
      if (filter.timeStatus == CompletionTimeStatus.overdue && !isOverdue) {
        return false;
      }
    }

    return true;
  }).toList();
}
