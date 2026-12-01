import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_tracker/core/constants/enums.dart';
import 'package:task_tracker/data/models/task_filter_state.dart';
import 'package:task_tracker/data/models/task_model.dart';

void main() {
  final now = DateTime(2026, 10, 29, 12, 0, 0); // Thursday

  TaskModel createTask({
    required String id,
    required String title,
    TaskPriority priority = TaskPriority.medium,
    TaskCategory category = TaskCategory.work,
    required DateTime createdAt,
    required DateTime endDate,
    bool isCompleted = false,
    DateTime? completedAt,
  }) {
    return TaskModel(
      id: id,
      title: title,
      userId: 'user_1',
      startDate: createdAt,
      endDate: endDate,
      createdAt: createdAt,
      priority: priority,
      category: category,
      isCompleted: isCompleted,
      completedAt: completedAt,
    );
  }

  group('Pending Tab Filtering', () {
    final pendingTasks = [
      createTask(
        id: '1',
        title: 'Task High Work Today',
        priority: TaskPriority.high,
        category: TaskCategory.work,
        createdAt: DateTime(2026, 10, 29, 9, 0), // Today
        endDate: DateTime(2026, 10, 30, 18, 0),
      ),
      createTask(
        id: '2',
        title: 'Task Med Personal Yesterday',
        priority: TaskPriority.medium,
        category: TaskCategory.personal,
        createdAt: DateTime(2026, 10, 28, 14, 0), // This Week (Wednesday)
        endDate: DateTime(2026, 10, 31, 18, 0),
      ),
      createTask(
        id: '3',
        title: 'Task Low Other Last Month',
        priority: TaskPriority.low,
        category: TaskCategory.other,
        createdAt: DateTime(2026, 9, 15, 10, 0), // Last Month
        endDate: DateTime(2026, 10, 1, 18, 0),
      ),
    ];

    test('Inactive filter returns all tasks intact', () {
      const filter = TaskFilterState();
      final result = applyTaskFilter(
        pendingTasks,
        filter,
        isCompletedTab: false,
        referenceNow: now,
      );
      expect(result.length, 3);
    });

    test(
      'Filters by single and multiple priorities (Case 1 Strict Filter)',
      () {
        const highFilter = TaskFilterState(
          selectedPriorities: {TaskPriority.high},
        );
        final highResult = applyTaskFilter(
          pendingTasks,
          highFilter,
          isCompletedTab: false,
          referenceNow: now,
        );
        expect(highResult.map((t) => t.id).toList(), ['1']);

        const multiPriorityFilter = TaskFilterState(
          selectedPriorities: {TaskPriority.high, TaskPriority.low},
        );
        final multiResult = applyTaskFilter(
          pendingTasks,
          multiPriorityFilter,
          isCompletedTab: false,
          referenceNow: now,
        );
        expect(multiResult.map((t) => t.id).toList(), ['1', '3']);
      },
    );

    test('Filters by category', () {
      const workFilter = TaskFilterState(
        selectedCategories: {TaskCategory.work},
      );
      final result = applyTaskFilter(
        pendingTasks,
        workFilter,
        isCompletedTab: false,
        referenceNow: now,
      );
      expect(result.map((t) => t.id).toList(), ['1']);
    });

    test(
      'Pending date filter strictly uses createdAt (Today, This Week, Custom)',
      () {
        const todayFilter = TaskFilterState(datePreset: DateFilterPreset.today);
        final todayResult = applyTaskFilter(
          pendingTasks,
          todayFilter,
          isCompletedTab: false,
          referenceNow: now,
        );
        expect(todayResult.map((t) => t.id).toList(), ['1']);

        const thisWeekFilter = TaskFilterState(
          datePreset: DateFilterPreset.thisWeek,
        );
        final thisWeekResult = applyTaskFilter(
          pendingTasks,
          thisWeekFilter,
          isCompletedTab: false,
          referenceNow: now,
        );
        expect(thisWeekResult.map((t) => t.id).toList(), ['1', '2']);

        final customFilter = TaskFilterState(
          datePreset: DateFilterPreset.custom,
          customDateRange: DateTimeRange(
            start: DateTime(2026, 9, 1),
            end: DateTime(2026, 9, 30),
          ),
        );
        final customResult = applyTaskFilter(
          pendingTasks,
          customFilter,
          isCompletedTab: false,
          referenceNow: now,
        );
        expect(customResult.map((t) => t.id).toList(), ['3']);
      },
    );

    test('Combined filter facets use AND logic', () {
      const combined = TaskFilterState(
        selectedPriorities: {TaskPriority.high},
        selectedCategories: {TaskCategory.personal}, // Mismatch!
      );
      final result = applyTaskFilter(
        pendingTasks,
        combined,
        isCompletedTab: false,
        referenceNow: now,
      );
      expect(result.isEmpty, true);
    });
  });

  group('Complete Tab Filtering', () {
    final completedTasks = [
      createTask(
        id: 'c1',
        title: 'Completed On-Time Work',
        priority: TaskPriority.high,
        category: TaskCategory.work,
        createdAt: DateTime(2026, 10, 1),
        endDate: DateTime(2026, 10, 29, 17, 0),
        isCompleted: true,
        completedAt: DateTime(2026, 10, 29, 15, 0), // Finished today, on-time
      ),
      createTask(
        id: 'c2',
        title: 'Completed Overdue Personal',
        priority: TaskPriority.low,
        category: TaskCategory.personal,
        createdAt: DateTime(2026, 10, 1),
        endDate: DateTime(2026, 10, 20, 12, 0),
        isCompleted: true,
        completedAt: DateTime(
          2026,
          10,
          25,
          14,
          0,
        ), // Finished past end date -> Overdue
      ),
    ];

    test('Filters Complete tasks by TimeStatus (On-Time vs Overdue)', () {
      const onTimeFilter = TaskFilterState(
        timeStatus: CompletionTimeStatus.onTime,
      );
      final onTimeResult = applyTaskFilter(
        completedTasks,
        onTimeFilter,
        isCompletedTab: true,
        referenceNow: now,
      );
      expect(onTimeResult.map((t) => t.id).toList(), ['c1']);

      const overdueFilter = TaskFilterState(
        timeStatus: CompletionTimeStatus.overdue,
      );
      final overdueResult = applyTaskFilter(
        completedTasks,
        overdueFilter,
        isCompletedTab: true,
        referenceNow: now,
      );
      expect(overdueResult.map((t) => t.id).toList(), ['c2']);
    });

    test('Complete date filter strictly uses completedAt (Finished Date)', () {
      const todayFilter = TaskFilterState(datePreset: DateFilterPreset.today);
      final result = applyTaskFilter(
        completedTasks,
        todayFilter,
        isCompletedTab: true,
        referenceNow: now,
      );
      expect(result.map((t) => t.id).toList(), ['c1']);
    });
  });
}
