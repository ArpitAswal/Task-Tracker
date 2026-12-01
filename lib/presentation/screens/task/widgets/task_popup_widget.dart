import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:task_tracker/core/localization/app_localizations.dart';
import 'package:task_tracker/core/services/device_settings_service.dart';
import 'package:task_tracker/core/services/notification_service.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import '../../../../core/constants/enums.dart';
import '../../../../core/utils/extensions/widget_extensions.dart';
import '../../../../core/utils/loading_overlay.dart';
import '../../../../core/utils/message_utils.dart';
import '../../../../data/models/task_model.dart';
import '../../../providers/task_provider.dart';

class AddTaskSheet extends StatefulWidget {
  final String popupTitle;
  final TaskModel? task;
  final bool isBottomSheet;

  /// ✨ Optional task for editing
  final TaskProvider provider;

  const AddTaskSheet({
    super.key,
    required this.popupTitle,
    required this.provider,
    this.task,
    this.isBottomSheet = false,
  });

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late DateTime _selectedDate;
  late DateTime _reminderAt;
  late TaskPriority _priority;
  late TaskCategory _category;
  bool _hasReminder = false;

  AppLocalizations? get l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title);
    _descriptionController = TextEditingController(text: task?.description);

    final now = DateTime.now();
    // Default new tasks to +2h from now so tapping Create right away never
    // fails the future-due-date validation, and reminder defaults to +1h.
    _selectedDate = task?.endDate ?? now.add(const Duration(hours: 2));
    _reminderAt =
        task?.reminderAt ?? _selectedDate.subtract(const Duration(hours: 1));
    _hasReminder = task?.reminderAt != null;

    _priority = task?.priority ?? TaskPriority.medium;
    _category = task?.category ?? TaskCategory.other;

    // Defer clearing stale field errors until after initState so Provider
    // never invokes notifyListeners() synchronously during the initial build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.provider.clearError();
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool _validate() {
    widget.provider.clearError();

    bool valid = true;

    if (_titleController.text.trim().isEmpty) {
      widget.provider.setTitleError(l10n?.titleIsRequired ?? "");
      valid = false;
    } else {
      widget.provider.setTitleError("");
    }

    if (_descriptionController.text.trim().isEmpty) {
      widget.provider.setDescriptionError(l10n?.descriptionIsRequired ?? "");
      valid = false;
    } else {
      widget.provider.setDescriptionError("");
    }

    final now = DateTime.now();
    if (_selectedDate.isBefore(now)) {
      context.showErrorToast(
        l10n?.translate('date_passed') ??
            "Selected date & time are already passed",
      );
      valid = false;
    } else if (_hasReminder && _reminderAt.isBefore(now)) {
      context.showErrorToast(
        l10n?.translate('reminder_passed') ?? "Reminder time passed",
      );
      valid = false;
    } else if (_hasReminder && !_reminderAt.isBefore(_selectedDate)) {
      context.showErrorToast(
        l10n?.translate('reminder_out') ??
            "Reminder time must be before task finish time",
      );
      valid = false;
    }

    return valid;
  }

  Future<DateTime?> _pickDate(DateTime initialDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Clamp initialDate >= firstDate so editing an overdue task never triggers
    // showDatePicker's initialDate assertion.
    final safeInitialDate = initialDate.isBefore(today) ? today : initialDate;

    return showDatePicker(
      context: context,
      initialDate: safeInitialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: ThemeData().copyWith(
            colorScheme: (context.isDarkMode)
                ? ColorScheme.dark(
                    primary: context.theme.colorScheme.secondary,
                    onPrimary: context.theme.colorScheme.onPrimary,
                    onSurface: context.theme.colorScheme.secondary,
                  )
                : ColorScheme.light(
                    primary: context.theme.colorScheme.secondary,
                    onPrimary: context.theme.colorScheme.onSecondary,
                    onSurface: context.theme.colorScheme.onPrimary,
                  ),
            datePickerTheme: DatePickerThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.0),
                side: BorderSide(
                  color: context.colorScheme.primary,
                  width: 2.0,
                ),
              ),
              cancelButtonStyle: context.theme.textButtonTheme.style,
              confirmButtonStyle: context.theme.textButtonTheme.style,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 600.0,
                maxHeight: 700.0,
              ),
              child: child!,
            ),
          ),
        );
      },
    );
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initialTime) {
    return showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: ThemeData().copyWith(
            textTheme: context.textTheme,
            colorScheme: (context.isDarkMode)
                ? ColorScheme.dark(
                    primary: context.theme.colorScheme.secondary,
                    onPrimary: context.theme.colorScheme.onPrimary,
                    onSurface: context.theme.colorScheme.secondary,
                  )
                : ColorScheme.light(
                    primary: context.theme.colorScheme.secondary,
                    onPrimary: context.theme.colorScheme.onSecondary,
                    onSurface: context.theme.colorScheme.onPrimary,
                  ),
            timePickerTheme: TimePickerThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.0),
                side: BorderSide(
                  color: context.colorScheme.primary,
                  width: 2.0,
                ),
              ),
              cancelButtonStyle: context.theme.textButtonTheme.style,
              confirmButtonStyle: context.theme.textButtonTheme.style,
            ),
          ),
          child: Center(
            child: Transform.scale(
              scale: context.isTablet ? 1.5 : 0.9,
              child: child!,
            ),
          ),
        );
      },
    );
  }

  Future<void> _submit() async {
    if (!_validate()) return;

    // Only check notification/battery settings when the user opted into a reminder.
    if (_hasReminder) {
      await _prepareReminderReliabilityChecks();
      if (!mounted) return;
    }

    final isEditing = widget.task != null;
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final navigator = Navigator.of(context);
    final overlay = Overlay.of(context, rootOverlay: true);
    final successMsg =
        l10n?.translate(isEditing ? 'task_update' : 'task_create') ??
        (isEditing ? 'Task Updated Successfully' : 'Task Created Successfully');

    final Future<bool> operation;
    if (isEditing) {
      final updatedTask = widget.task!.copyWith(
        title: title,
        description: description,
        endDate: _selectedDate,
        reminderAt: _hasReminder ? _reminderAt : null,
        clearReminder: !_hasReminder,
        priority: _priority,
        category: _category,
      );

      operation = widget.provider.updateTask(updatedTask: updatedTask);
    } else {
      operation = widget.provider.createTask(
        title: title,
        description: description,
        endDate: _selectedDate,
        reminderAt: _hasReminder ? _reminderAt : null,
        priority: _priority,
        category: _category,
      );
    }

    // Keep the sheet mounted while LoadingOverlay runs so context remains valid,
    // then dismiss and show toast on the captured root overlay.
    final success = await context.withLoading(
      message: isEditing
          ? (l10n?.translate('updating_task') ?? 'Updating Task...')
          : (l10n?.translate('creating_task') ?? 'Creating Task...'),
      future: operation,
    );

    if (!mounted) return;

    if (success) {
      navigator.pop();
      MessageUtils.showSuccessToastWithOverlay(overlay, successMsg);
    } else {
      debugPrint("# AppError:---> ${widget.provider.errorMessage}");
      context.showErrorToast(
        widget.provider.errorMessage ?? 'unexpected_error',
      );
    }
  }

  Future<void> _prepareReminderReliabilityChecks() async {
    // First verify notification permission, because without it no reminder can
    // be shown on either Android or iOS.
    final notificationsEnabled =
        await NotificationService.requestNotificationPermissionsIfNeeded();
    if (!mounted) return;

    if (!notificationsEnabled) {
      final openSettings = await context.showAlertDialog(
        title:
            l10n?.translate('notification_permission_title') ??
            'Allow Notifications',
        message:
            l10n?.translate('notification_permission_message') ??
            'Task reminders need notification access. You can still save the task, but reminders will not appear until notifications are enabled.',
        confirmText: l10n?.translate('open_settings') ?? 'Open Settings',
        cancelText: l10n?.translate('later') ?? 'Later',
      );

      if (openSettings == true) {
        await DeviceSettingsService.openNotificationSettings();
      }
    }

    // Battery optimization is only meaningful on Android. When active, it may
    // delay reminders even if notification permission is already granted.
    final batteryOptimizationDisabled =
        await DeviceSettingsService.isIgnoringBatteryOptimizations();
    if (!mounted || batteryOptimizationDisabled != false) return;

    final openSettings = await context.showAlertDialog(
      title:
          l10n?.translate('battery_optimization_warning_title') ??
          'Battery Optimization Active',
      message:
          l10n?.translate('battery_optimization_warning_message') ??
          'Battery optimization may delay task reminders on some Android devices. You can still save the task now and whitelist the app for more reliable alerts.',
      confirmText: l10n?.translate('open_settings') ?? 'Open Settings',
      cancelText: l10n?.translate('later') ?? 'Later',
    );

    if (openSettings == true) {
      await DeviceSettingsService.openBatteryOptimizationSettings(
        requestIgnore: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lineColor = theme.colorScheme.primary;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: context.isCompact ? double.infinity : 540,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // PopupItemLauncher animates from the circular FAB (~48dp); skip
          // laying out wide form rows during transient <160dp Hero frames.
          if (constraints.maxWidth < 160) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: EdgeInsets.only(
              left: context.horizontalPadding,
              right: context.horizontalPadding,
              bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
            ),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16),
                  _Header(title: widget.popupTitle, color: lineColor),
                  const SizedBox(height: 12),

                  // Observe only titleError so typing/toggling elsewhere avoids unnecessary rebuilds.
                  Selector<TaskProvider, String>(
                    selector: (_, provider) => provider.titleError,
                    builder: (_, titleError, __) {
                      return _TaskTextField(
                        controller: _titleController,
                        label: l10n?.taskTitleLabel ?? "Task Label",
                        error: titleError,
                        maxLength: 40,
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // Observe only descriptionError for scoped validation feedback.
                  Selector<TaskProvider, String>(
                    selector: (_, provider) => provider.descriptionError,
                    builder: (_, descriptionError, __) {
                      return _TaskTextField(
                        controller: _descriptionController,
                        label:
                            l10n?.taskDescriptionLabel ?? "Description Label",
                        error: descriptionError,
                        maxLength: 80,
                      );
                    },
                  ),

                  const SizedBox(height: 12),
                  _PriorityDropdown(
                    value: _priority,
                    onChanged: (v) => setState(() => _priority = v),
                  ),
                  const SizedBox(height: 12),
                  _CategoryDropdown(
                    value: _category,
                    onChanged: (v) => setState(() => _category = v),
                  ),

                  const SizedBox(height: 16),

                  Row(
                    children: [
                      _CompactPickerTile(
                        title: l10n?.translate('due_date') ?? 'Due Date',
                        value: DateFormat('MMM dd, yyyy').format(_selectedDate),
                        icon: Icons.calendar_today,
                        onTap: () async {
                          final picked = await _pickDate(_selectedDate);
                          if (picked != null && mounted) {
                            setState(() {
                              _selectedDate = picked.copyWith(
                                hour: _selectedDate.hour,
                                minute: _selectedDate.minute,
                              );
                            });
                          }
                        },
                      ),
                      const SizedBox(width: 12),
                      _CompactPickerTile(
                        title:
                            l10n?.translate('finish_time') ??
                            'End Of Task Time',
                        value: TimeOfDay.fromDateTime(
                          _selectedDate,
                        ).format(context),
                        icon: Icons.access_time,
                        onTap: () async {
                          final picked = await _pickTime(
                            TimeOfDay.fromDateTime(_selectedDate),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _selectedDate = DateTime(
                                _selectedDate.year,
                                _selectedDate.month,
                                _selectedDate.day,
                                picked.hour,
                                picked.minute,
                              );
                            });
                          }
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n?.translate('set_reminder') ?? 'Set Reminder',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Transform.scale(
                        scale: 0.85,
                        child: Switch(
                          value: _hasReminder,
                          activeThumbColor: context.colorScheme.primary,
                          onChanged: (val) {
                            setState(() {
                              _hasReminder = val;
                              // If enabling reminder and current reminderAt is past or
                              // after the finish time, default to 30m before finish.
                              if (val) {
                                final now = DateTime.now();
                                if (_reminderAt.isBefore(now) ||
                                    !_reminderAt.isBefore(_selectedDate)) {
                                  final candidate = _selectedDate.subtract(
                                    const Duration(minutes: 30),
                                  );
                                  _reminderAt = candidate.isAfter(now)
                                      ? candidate
                                      : now.add(const Duration(minutes: 5));
                                }
                              }
                            });
                          },
                        ),
                      ),
                    ],
                  ),

                  if (_hasReminder) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _CompactPickerTile(
                          title:
                              l10n?.translate('reminder_date') ??
                              'Task Reminder Date',
                          value: DateFormat('MMM dd, yyyy').format(_reminderAt),
                          icon: Icons.calendar_today,
                          onTap: () async {
                            final picked = await _pickDate(_reminderAt);
                            if (picked != null && mounted) {
                              setState(() {
                                _reminderAt = picked.copyWith(
                                  hour: _reminderAt.hour,
                                  minute: _reminderAt.minute,
                                );
                              });
                            }
                          },
                        ),
                        const SizedBox(width: 12),
                        _CompactPickerTile(
                          title:
                              l10n?.translate('reminder_time') ??
                              'Task Reminder Time',
                          value: TimeOfDay.fromDateTime(
                            _reminderAt,
                          ).format(context),
                          icon: Icons.access_time,
                          onTap: () async {
                            final picked = await _pickTime(
                              TimeOfDay.fromDateTime(_reminderAt),
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                _reminderAt = DateTime(
                                  _reminderAt.year,
                                  _reminderAt.month,
                                  _reminderAt.day,
                                  picked.hour,
                                  picked.minute,
                                );
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  _FooterButtons(
                    onCancel: () {
                      widget.provider.clearError();
                      Navigator.pop(context);
                    },
                    onSubmit: _submit,
                    cancelLabel: l10n?.translate('cancel'),
                    confirmLabel: (widget.task != null)
                        ? (l10n?.translate('update') ?? 'Update')
                        : (l10n?.translate('create') ?? 'Create'),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TaskTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String error;
  final int maxLength;

  const _TaskTextField({
    required this.controller,
    required this.label,
    required this.error,
    required this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLength: maxLength,
      textCapitalization: TextCapitalization.sentences,
      cursorColor: Theme.of(context).colorScheme.primary,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration: InputDecoration(
        labelText: label,
        errorText: error.isEmpty ? null : error,
        counterStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
        border: OutlineInputBorder(
          borderSide: BorderSide(
            color: context.colorScheme.primary,
            width: 0.5,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(
            color: context.colorScheme.primary,
            width: 0.5,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(
            color: context.colorScheme.primary,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String title;
  final Color color;

  const _Header({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.bold, color: color);

    return Row(
      children: [
        Expanded(child: Divider(color: color)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(title, style: style),
        ),
        Expanded(child: Divider(color: color)),
      ],
    );
  }
}

class _PriorityDropdown extends StatelessWidget {
  final TaskPriority value;
  final ValueChanged<TaskPriority> onChanged;

  const _PriorityDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return DropdownButtonFormField<TaskPriority>(
      initialValue: value,
      decoration: InputDecoration(labelText: l10n.priority),
      dropdownColor: context.theme.cardTheme.color,
      isDense: true,
      isExpanded: true,
      items: TaskPriority.values.map((p) {
        return DropdownMenuItem(
          value: p,
          child: Row(
            children: [
              Icon(
                Icons.flag,
                size: 18,
                color: p == TaskPriority.high
                    ? Colors.red
                    : p == TaskPriority.medium
                    ? Colors.orange
                    : Colors.green,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _priorityLabel(p, l10n),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (v) => onChanged(v!),
    );
  }

  String _priorityLabel(TaskPriority p, AppLocalizations l10n) {
    switch (p) {
      case TaskPriority.high:
        return l10n.translate('priorityHigh');
      case TaskPriority.medium:
        return l10n.translate('priorityMedium');
      case TaskPriority.low:
        return l10n.translate('priorityLow');
    }
  }
}

class _CategoryDropdown extends StatelessWidget {
  final TaskCategory value;
  final ValueChanged<TaskCategory> onChanged;

  const _CategoryDropdown({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return DropdownButtonFormField<TaskCategory>(
      initialValue: value,
      decoration: InputDecoration(labelText: l10n.category),
      dropdownColor: context.theme.cardTheme.color,
      isDense: true,
      isExpanded: true,
      items: TaskCategory.values.map((c) {
        return DropdownMenuItem(
          value: c,
          child: Row(
            children: [
              Icon(
                Icons.flag,
                size: 18,
                color: c == TaskCategory.work
                    ? Colors.red
                    : c == TaskCategory.other
                    ? Colors.orange
                    : Colors.green,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _categoryLabel(c, l10n),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (v) => onChanged(v!),
    );
  }

  String _categoryLabel(TaskCategory c, AppLocalizations l10n) {
    switch (c) {
      case TaskCategory.other:
        return l10n.translate('other');
      case TaskCategory.personal:
        return l10n.translate('personal');
      case TaskCategory.work:
        return l10n.translate('work');
    }
  }
}

class _CompactPickerTile extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _CompactPickerTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(
              color: context.colorScheme.primary.withValues(alpha: 0.5),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.textTheme.labelSmall?.copyWith(
                  color: context.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      value,
                      style: context.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(icon, size: 16, color: context.colorScheme.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FooterButtons extends StatelessWidget {
  final VoidCallback onCancel;
  final VoidCallback onSubmit;
  final String confirmLabel;
  final String? cancelLabel;

  const _FooterButtons({
    required this.onCancel,
    required this.onSubmit,
    required this.confirmLabel,
    this.cancelLabel = "Cancel",
  });

  @override
  Widget build(BuildContext context) {
    final resolvedCancel =
        cancelLabel ?? AppLocalizations.of(context)?.cancel ?? 'Cancel';
    return Row(
      children: [
        Expanded(
          child: context.themedOutlinedButton(
            label: resolvedCancel,
            onPressed: onCancel,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: context.themedElevatedButton(
            label: confirmLabel,
            onPressed: onSubmit,
          ),
        ),
      ],
    );
  }
}
