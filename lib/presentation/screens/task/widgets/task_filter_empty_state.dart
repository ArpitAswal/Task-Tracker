import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/extensions/context_extension.dart';

/// Clean adaptive empty state displayed when active task filters yield zero results.
///
/// Complies with `rules/platforms/flutter-adaptive-ui.md`:
/// - Safe scrollability on compact and landscape short viewports (`height <= 550`).
/// - 48x48dp minimum touch target for CTA button.
/// - Semantic theme color roles for light and dark parity.
class TaskFilterEmptyState extends StatelessWidget {
  final VoidCallback onResetFilters;

  const TaskFilterEmptyState({super.key, required this.onResetFilters});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final loc = AppLocalizations.of(context);
    final isShort = context.isShortViewport;

    return Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: context.horizontalPadding,
          vertical: isShort ? 12.0 : context.verticalSpacing,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: isShort ? 56 : 72,
                height: isShort ? 56 : 72,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.filter_alt_off_rounded,
                  size: isShort ? 28 : 36,
                  color: colorScheme.primary,
                ),
              ),
              SizedBox(height: isShort ? 12 : 20),
              Text(
                loc?.translate('no_matching_tasks') ??
                    'No matching tasks found',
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
              const SizedBox(height: 8),
              Text(
                loc?.translate('no_matching_tasks_desc') ??
                    'Try clearing or modifying your filter criteria to see your tasks.',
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
              SizedBox(height: isShort ? 16 : 24),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 160),
                child: FilledButton.tonalIcon(
                  onPressed: onResetFilters,
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  label: Text(
                    loc?.translate('reset_filters') ?? 'Reset Filters',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
