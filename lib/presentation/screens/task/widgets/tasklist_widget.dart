import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:task_tracker/core/constants/app_constants.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/data/models/task_model.dart';
import 'package:task_tracker/presentation/screens/task/widgets/task_filter_empty_state.dart';
import 'package:task_tracker/presentation/screens/task/widgets/taskcard_widget.dart';
import 'package:task_tracker/presentation/widgets/common/custom_shimmer_widget.dart';

/// Renders an adaptive task list across Mobile, Tablet, and Desktop viewports:
/// - Empty with active filters -> [TaskFilterEmptyState] with Reset CTA
/// - Empty without filters -> Scrollable Lottie + localized guidance message
/// - Compact (`< 600 || height <= 550`) -> Full-width single column list
/// - Medium (`600..840 && height > 550`) -> Centered `maxWidth: 680` list
/// - Expanded (`> 840 && height > 550`) -> Centered `maxWidth: 1040` 2-column grid
Widget buildTaskList(
  List<TaskModel> tasks,
  BuildContext context,
  bool isCompleted, {
  bool hasActiveFilter = false,
  VoidCallback? onResetFilter,
}) {
  if (tasks.isEmpty) {
    if (hasActiveFilter && onResetFilter != null) {
      return TaskFilterEmptyState(onResetFilters: onResetFilter);
    }

    return _EmptyTasksPlaceholder(isCompleted: isCompleted);
  }

  // Reserve space below the final card so the Home FAB never covers actions.
  final bottomFabClearance = context.isTablet ? 96.0 : 88.0;
  final horizontalPad = context.horizontalPadding;

  // Expanded viewports (> 840 && height > 550) render 2-column paired rows so
  // variable-height task descriptions/chips never suffer aspect-ratio clipping.
  if (context.isExpanded) {
    final rowCount = (tasks.length / 2).ceil();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: ListView.builder(
          itemCount: rowCount,
          padding: EdgeInsets.fromLTRB(
            horizontalPad,
            8,
            horizontalPad,
            bottomFabClearance,
          ),
          itemBuilder: (context, rowIndex) {
            final leftIndex = rowIndex * 2;
            final rightIndex = leftIndex + 1;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: buildTaskCard(tasks[leftIndex], context)),
                const SizedBox(width: 16),
                Expanded(
                  child: rightIndex < tasks.length
                      ? buildTaskCard(tasks[rightIndex], context)
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // Medium (tablet portrait) constrains line length to 680dp; Compact uses full width.
  return Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.isMedium ? 680 : double.infinity,
      ),
      child: ListView.builder(
        itemCount: tasks.length,
        padding: EdgeInsets.fromLTRB(
          horizontalPad,
          8,
          horizontalPad,
          bottomFabClearance,
        ),
        itemBuilder: (context, index) {
          return buildTaskCard(tasks[index], context);
        },
      ),
    ),
  );
}

/// Adaptive shimmer loading skeleton matching the responsive width/column layout
/// of [buildTaskList].
Widget buildTaskLoadingShimmer(BuildContext context) {
  final horizontalPad = context.horizontalPadding;

  if (context.isExpanded) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: ListView.builder(
          itemCount: 4,
          padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 8),
          itemBuilder: (_, __) => const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: TaskCardShimmer()),
              SizedBox(width: 16),
              Expanded(child: TaskCardShimmer()),
            ],
          ),
        ),
      ),
    );
  }

  return Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.isMedium ? 680 : double.infinity,
      ),
      child: ListView.builder(
        itemCount: context.isMedium ? 7 : 5,
        padding: EdgeInsets.symmetric(horizontal: horizontalPad, vertical: 8),
        itemBuilder: (_, __) => const TaskCardShimmer(),
      ),
    ),
  );
}

/// Scroll-safe empty state when a tab has no tasks and no filters are applied.
class _EmptyTasksPlaceholder extends StatelessWidget {
  final bool isCompleted;

  const _EmptyTasksPlaceholder({required this.isCompleted});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final loc = AppLocalizations.of(context);
    final isShort = context.isShortViewport;

    final lottieHeight = isShort
        ? 110.0
        : (context.isTablet
              ? context.screenHeight * 0.34
              : context.screenHeight * 0.26);

    final titleKey = isCompleted ? 'no_completed_tasks' : 'no_pending_tasks';
    final descKey = isCompleted
        ? 'no_completed_tasks_desc'
        : 'no_pending_tasks_desc';

    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: context.horizontalPadding,
          vertical: isShort ? 8 : context.verticalSpacing,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: lottieHeight,
                width: double.infinity,
                child: Lottie.asset(
                  AppConstants.taskLottie,
                  fit: BoxFit.contain,
                  repeat: true,
                  reverse: true,
                  options: LottieOptions(enableMergePaths: true),
                ),
              ),
              SizedBox(height: isShort ? 8 : 14),
              Text(
                loc?.translate(titleKey) ??
                    (isCompleted
                        ? 'No completed tasks yet'
                        : 'No pending tasks yet'),
                textAlign: TextAlign.center,
                style:
                    (context.isCompact
                            ? theme.textTheme.titleMedium
                            : theme.textTheme.titleLarge)
                        ?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
              ),
              const SizedBox(height: 6),
              Text(
                loc?.translate(descKey) ??
                    (isCompleted
                        ? 'Complete a pending task to see your progress here.'
                        : 'Tap the + button below to create your first task.'),
                textAlign: TextAlign.center,
                style:
                    (context.isCompact
                            ? theme.textTheme.bodyMedium
                            : theme.textTheme.bodyLarge)
                        ?.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.7),
                          height: 1.4,
                        ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
