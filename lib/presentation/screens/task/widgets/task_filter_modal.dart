import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/extensions/context_extension.dart';
import '../../../../data/models/task_filter_state.dart';
import '../../../providers/task_provider.dart';

/// Modal bottom sheet / adaptive dialog for configuring task filters.
///
/// Follows `rules/platforms/flutter-adaptive-ui.md`:
/// - Renders as bottom sheet on compact viewports (`width < 600` or `height <= 550`).
/// - Renders as a centered constrained dialog (`maxWidth: 520`) on medium/expanded viewports.
/// - Minimum 48x48dp tap targets with ripple feedback.
/// - Handles `height <= 550` landscape guards and keyboard clearance safely.
class TaskFilterModal extends StatefulWidget {
  final bool isCompletedTab;

  const TaskFilterModal({super.key, required this.isCompletedTab});

  /// Displays the filter modal adaptively based on the current viewport envelope.
  static Future<void> show(
    BuildContext context, {
    required bool isCompletedTab,
  }) {
    if (context.isCompact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => TaskFilterModal(isCompletedTab: isCompletedTab),
      );
    } else {
      return showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
            child: TaskFilterModal(isCompletedTab: isCompletedTab),
          ),
        ),
      );
    }
  }

  @override
  State<TaskFilterModal> createState() => _TaskFilterModalState();
}

class _TaskFilterModalState extends State<TaskFilterModal> {
  late Set<TaskPriority> _selectedPriorities;
  late Set<TaskCategory> _selectedCategories;
  late DateFilterPreset _datePreset;
  DateTimeRange? _customDateRange;
  late CompletionTimeStatus _timeStatus;
  String? _selectedSortBy;

  @override
  void initState() {
    super.initState();
    final provider = context.read<TaskProvider>();
    final currentFilter = widget.isCompletedTab
        ? provider.completedFilterState
        : provider.pendingFilterState;

    _selectedPriorities = Set<TaskPriority>.from(
      currentFilter.selectedPriorities,
    );
    _selectedCategories = Set<TaskCategory>.from(
      currentFilter.selectedCategories,
    );
    _datePreset = currentFilter.datePreset;
    _customDateRange = currentFilter.customDateRange;
    _timeStatus = currentFilter.timeStatus;
    _selectedSortBy = currentFilter.sortBy;
  }

  void _resetDraft() {
    setState(() {
      _selectedPriorities = <TaskPriority>{};
      _selectedCategories = <TaskCategory>{};
      _datePreset = DateFilterPreset.all;
      _customDateRange = null;
      _timeStatus = CompletionTimeStatus.all;
      _selectedSortBy = null;
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year - 5, 1, 1);
    final lastDate = DateTime(now.year + 5, 12, 31);

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange:
          _customDateRange ??
          DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );

    if (picked != null) {
      setState(() {
        _customDateRange = picked;
        _datePreset = DateFilterPreset.custom;
      });
    }
  }

  void _applyFilters() {
    final provider = context.read<TaskProvider>();
    final newFilter = TaskFilterState(
      selectedPriorities: _selectedPriorities,
      selectedCategories: _selectedCategories,
      datePreset: widget.isCompletedTab ? DateFilterPreset.all : _datePreset,
      customDateRange:
          !widget.isCompletedTab && _datePreset == DateFilterPreset.custom
          ? _customDateRange
          : null,
      timeStatus: widget.isCompletedTab
          ? _timeStatus
          : CompletionTimeStatus.all,
      sortBy: widget.isCompletedTab ? null : _selectedSortBy,
    );

    if (widget.isCompletedTab) {
      provider.updateCompletedFilter(newFilter);
    } else {
      provider.updatePendingFilter(newFilter);
    }

    final targetSort = _selectedSortBy ?? 'dueDate';
    if (provider.sortBy != targetSort) {
      provider.setSortBy(targetSort);
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final loc = AppLocalizations.of(context);
    final isShort = context.isShortViewport;

    final hasDraftFilters =
        _selectedPriorities.isNotEmpty ||
        _selectedCategories.isNotEmpty ||
        (!widget.isCompletedTab && _datePreset != DateFilterPreset.all) ||
        (_timeStatus != CompletionTimeStatus.all && widget.isCompletedTab) ||
        (!widget.isCompletedTab && _selectedSortBy != null);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle for bottom sheet
          if (context.isCompact)
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

          // Header Row
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      color: colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      loc?.translate('filters') ?? 'Filters',
                      style:
                          (context.isCompact
                                  ? theme.textTheme.titleLarge
                                  : theme.textTheme.headlineSmall)
                              ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Row(
                  children: [
                    if (hasDraftFilters)
                      TextButton(
                        onPressed: _resetDraft,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: Text(
                          loc?.translate('clear_all') ?? 'Clear All',
                          style:
                              (context.isCompact
                                      ? theme.textTheme.labelLarge
                                      : theme.textTheme.titleMedium)
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.error,
                                  ),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Scrollable Filter Options
          Flexible(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: context.horizontalPadding,
                vertical: isShort ? 10.0 : 16.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Priority Section (all priorities always selectable)
                  _buildSectionHeader(
                    title: loc?.translate('priority') ?? 'Priority',
                    icon: Icons.flag_outlined,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: TaskPriority.values.map((priority) {
                      final isSelected = _selectedPriorities.contains(priority);
                      return FilterChip(
                        label: Text(
                          loc?.translate(
                                'priority${priority.name.capitalize()}',
                              ) ??
                              priority.name.capitalize(),
                          style: context.textTheme.labelLarge?.copyWith(
                            color: isSelected
                                ? colorScheme.onSecondary
                                : colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: isSelected,
                        backgroundColor: colorScheme.onSecondary,
                        selectedColor: colorScheme.primary,
                        onSelected: (selected) {
                          setState(() {
                            _selectedPriorities.clear();
                            if (selected) {
                              _selectedPriorities.add(priority);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  SizedBox(height: isShort ? 12 : 20),

                  // 2. Category Section (all categories always selectable)
                  _buildSectionHeader(
                    title: loc?.translate('category') ?? 'Category',
                    icon: Icons.folder_outlined,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: TaskCategory.values.map((category) {
                      final isSelected = _selectedCategories.contains(category);
                      return FilterChip(
                        label: Text(
                          loc?.translate(category.name.toLowerCase()) ??
                              category.name.capitalize(),
                          style: context.textTheme.labelLarge?.copyWith(
                            color: isSelected
                                ? colorScheme.onSecondary
                                : colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        selected: isSelected,
                        backgroundColor: colorScheme.onSecondary,
                        selectedColor: colorScheme.primary,
                        onSelected: (selected) {
                          setState(() {
                            _selectedCategories.clear();
                            if (selected) {
                              _selectedCategories.add(category);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),

                  // 3. Date Filter Section (Pending tab only)
                  if (!widget.isCompletedTab) ...[
                    SizedBox(height: isShort ? 12 : 20),
                    _buildSectionHeader(
                      title: loc?.translate('created_date') ?? 'Created Date',
                      icon: Icons.calendar_month_outlined,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: Text(
                            loc?.translate('today') ?? 'Today',
                            style: context.textTheme.labelLarge?.copyWith(
                              color: (_datePreset == DateFilterPreset.today)
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _datePreset == DateFilterPreset.today,
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            setState(() {
                              _datePreset = selected
                                  ? DateFilterPreset.today
                                  : DateFilterPreset.all;
                              _customDateRange = null;
                            });
                          },
                        ),
                        FilterChip(
                          label: Text(
                            loc?.translate('this_week') ?? 'This Week',
                            style: context.textTheme.labelLarge?.copyWith(
                              color: (_datePreset == DateFilterPreset.thisWeek)
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _datePreset == DateFilterPreset.thisWeek,
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            setState(() {
                              _datePreset = selected
                                  ? DateFilterPreset.thisWeek
                                  : DateFilterPreset.all;
                              _customDateRange = null;
                            });
                          },
                        ),
                        FilterChip(
                          label: Text(
                            _datePreset == DateFilterPreset.custom &&
                                    _customDateRange != null
                                ? '${DateFormat('MM/dd').format(_customDateRange!.start)} - ${DateFormat('MM/dd').format(_customDateRange!.end)}'
                                : (loc?.translate('custom_range') ??
                                      'Custom Range'),
                            style: context.textTheme.labelLarge?.copyWith(
                              color: (_datePreset == DateFilterPreset.custom)
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _datePreset == DateFilterPreset.custom,
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            if (!selected) {
                              setState(() {
                                _datePreset = DateFilterPreset.all;
                                _customDateRange = null;
                              });
                            } else {
                              _pickCustomDateRange();
                            }
                          },
                        ),
                      ],
                    ),
                  ],

                  // 4. Time Status Section (Complete tab only, no pre-selected option)
                  if (widget.isCompletedTab) ...[
                    SizedBox(height: isShort ? 12 : 20),
                    _buildSectionHeader(
                      title: loc?.translate('time_status') ?? 'Time Status',
                      icon: Icons.timer_outlined,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: Text(
                            loc?.translate('on_time') ?? 'On-Time',
                            style: context.textTheme.labelLarge?.copyWith(
                              color:
                                  (_timeStatus == CompletionTimeStatus.onTime)
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _timeStatus == CompletionTimeStatus.onTime,
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            setState(() {
                              _timeStatus = selected
                                  ? CompletionTimeStatus.onTime
                                  : CompletionTimeStatus.all;
                            });
                          },
                        ),
                        FilterChip(
                          label: Text(
                            loc?.translate('overdue') ?? 'Overdue',
                            style: context.textTheme.labelLarge?.copyWith(
                              color:
                                  (_timeStatus == CompletionTimeStatus.overdue)
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _timeStatus == CompletionTimeStatus.overdue,
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            setState(() {
                              _timeStatus = selected
                                  ? CompletionTimeStatus.overdue
                                  : CompletionTimeStatus.all;
                            });
                          },
                        ),
                      ],
                    ),
                  ],

                  // 5. Sort Section (Pending tab only, Due Date, no pre-selected option)
                  if (!widget.isCompletedTab) ...[
                    SizedBox(height: isShort ? 12 : 20),
                    _buildSectionHeader(
                      title: loc?.translate('sort_by') ?? 'Sort By',
                      icon: Icons.sort_rounded,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: Text(
                            loc?.translate('sort_due_date') ?? 'Due Date',
                            style: context.textTheme.labelLarge?.copyWith(
                              color: (_selectedSortBy == 'dueDate')
                                  ? colorScheme.onSecondary
                                  : colorScheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          selected: _selectedSortBy == 'dueDate',
                          backgroundColor: colorScheme.onSecondary,
                          selectedColor: colorScheme.primary,
                          onSelected: (selected) {
                            setState(() {
                              _selectedSortBy = selected ? 'dueDate' : null;
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Apply Button Footer
          const Divider(height: 1),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.horizontalPadding,
              vertical: isShort ? 10 : 16,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _applyFilters,
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  loc?.translate('apply') ?? 'Apply',
                  style:
                      (context.isCompact
                              ? context.textTheme.titleMedium
                              : context.textTheme.titleLarge)
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSecondary,
                          ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({required String title, required IconData icon}) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
        ),
        const SizedBox(width: 6),
        Text(
          title,
          style:
              (context.isCompact
                      ? theme.textTheme.titleSmall
                      : theme.textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

extension _StringExtension on String {
  String capitalize() {
    if (isEmpty) return '';
    return '${this[0].toUpperCase()}${substring(1)}';
  }
}
