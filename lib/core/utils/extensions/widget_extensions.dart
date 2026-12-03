import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';

import '../../theme/app_colors.dart';

/// Extension methods on [BuildContext] for creating themed, reusable widgets.
///
/// These eliminate boilerplate by providing consistent styling from the theme,
/// replacing inline widget builders scattered across screens.
extension WidgetExtensions on BuildContext {
  // ============================================================================
  // TEXT FIELDS
  // ============================================================================

  /// Creates a themed [TextFormField] with consistent border styling.
  ///
  /// Uses [Theme.of(context)] for all colors and text styles.
  /// Supports validation, prefix icons, and keyboard types.
  Widget themedTextField({
    required TextEditingController controller,
    String? label,
    IconData? prefixIcon,
    String? hint,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    int? maxLength,
    int maxLines = 1,
    bool obscureText = false,
    Widget? suffixIcon,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    bool enabled = true,
    bool readOnly = false,
    String? errorText,
  }) {
    final theme = Theme.of(this);
    final isDark = theme.brightness == Brightness.dark;

    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      onChanged: onChanged,
      maxLength: maxLength,
      maxLines: maxLines,
      obscureText: obscureText,
      enabled: enabled,
      readOnly: readOnly,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      style: theme.textTheme.bodyLarge,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: theme.textTheme.bodyLarge,
        errorText: errorText,
        counterText: maxLength != null ? null : '',
        prefixIcon: prefixIcon != null
            ? Icon(
                prefixIcon,
                color: theme.colorScheme.primary.withValues(alpha: 0.7),
              )
            : null,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark
            ? AppColors.darkCardBackground
            : AppColors.lightCardBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
    );
  }

  // ============================================================================
  // BUTTONS
  // ============================================================================

  /// Creates a full-width themed [ElevatedButton] with optional loading state.
  ///
  /// Primary action button — uses theme primary color.
  Widget themedElevatedButton({
    required String label,
    required VoidCallback? onPressed,
    bool isLoading = false,
    IconData? icon,
    double? height,
    double? width,
  }) {
    final theme = Theme.of(this);
    final resolvedHeight = height ?? (isTablet || isDesktop ? 56.0 : 48.0);
    // Align CTA typography cleanly to M3 Title/Label scale across mobile & tablet
    final buttonTextStyle = theme.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
       color: colorScheme.onSecondary
    );

    return SizedBox(
      width: width ?? double.infinity,
      height: resolvedHeight,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: theme.elevatedButtonTheme.style,
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: (isTablet ? 28 : 20)),
                    const SizedBox(width: 8),
                  ],
                  Text(label, style: buttonTextStyle),
                ],
              ),
      ),
    );
  }

  /// Creates a full-width themed [OutlinedButton].
  ///
  /// Secondary action button — uses theme primary color outline.
  Widget themedOutlinedButton({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    double? height,
    double? width,
    Color? color,
  }) {
    final theme = Theme.of(this);
    final resolvedHeight = height ?? (isTablet || isDesktop ? 56.0 : 48.0);

    return SizedBox(
      width: width ?? double.infinity,
      height: resolvedHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color ?? theme.colorScheme.primary,
          side: BorderSide(
            color:
                color?.withValues(alpha: 0.4) ??
                theme.colorScheme.primary.withValues(
                  alpha: isDarkMode ? 0.8 : 0.4,
                ),
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: isTablet ? 28 : 20),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style:
                  (isCompact
                          ? theme.textTheme.titleSmall
                          : theme.textTheme.titleMedium)
                      ?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: color ?? theme.colorScheme.primary,
                      ),
            ),
          ],
        ),
      ),
    );
  }

  /// Creates a full-width danger/destructive button (e.g., Sign Out, Delete).
  ///
  /// Uses error color palette.
  Widget themedDangerButton({
    required String label,
    required VoidCallback? onPressed,
    IconData? icon,
    double? height,
    double? width,
  }) {
    final resolvedHeight = height ?? (isTablet || isDesktop ? 56.0 : 48.0);
    return SizedBox(
      width: width ?? double.infinity,
      height: resolvedHeight,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.error.withValues(alpha: 0.1),
          foregroundColor: AppColors.error,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: isTablet ? 28 : 20),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style:
                  (isCompact
                          ? Theme.of(this).textTheme.titleSmall
                          : Theme.of(this).textTheme.titleMedium)
                      ?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.error,
                      ),
            ),
          ],
        ),
      ),
    );
  }

  /// Creates a themed button for tab switching or segmented control.
  ///
  /// [isSelected] - Toggles between Elevated (selected) and Outlined (unselected) styles.
  Widget themedTabButton({
    required String label,
    required bool isSelected,
    required VoidCallback onPressed,
  }) {
    final theme = Theme.of(this);
    final borderRadius = BorderRadius.circular(isTablet ? 36 : 24);
    final tabTextStyle =
        (isCompact ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
            ?.copyWith(fontWeight: FontWeight.w600);

    if (isSelected) {
      return ElevatedButton(
        onPressed: onPressed,
        style: theme.elevatedButtonTheme.style?.copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 4),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: borderRadius),
          ),
        ),
        child: Text(label, style: tabTextStyle),
      );
    } else {
      return OutlinedButton(
        onPressed: onPressed,
        style: theme.outlinedButtonTheme.style?.copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 4),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: borderRadius),
          ),
        ),
        child: Text(label, style: tabTextStyle),
      );
    }
  }
}
