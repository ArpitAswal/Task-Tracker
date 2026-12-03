import 'package:flutter/material.dart';
import 'package:task_tracker/core/utils/extensions/context_extension.dart';
import 'package:task_tracker/data/models/image_data.dart';

import '../../../data/models/onboarding_model.dart';
import '../../widgets/common/app_image.dart';

class OnboardingPage extends StatelessWidget {
  final OnboardingModel data;

  const OnboardingPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isShort = context.isShortViewport;
    final isCompact = context.isCompact;
    final isExpanded = context.isExpanded;

    // Map M3 typographic hierarchy responsively without overriding raw font sizes
    final titleStyle =
        (isShort
                ? theme.textTheme.titleLarge
                : (isCompact
                      ? theme.textTheme.headlineSmall
                      : (isExpanded
                            ? theme.textTheme.headlineLarge
                            : theme.textTheme.headlineMedium)))
            ?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            );

    final descriptionStyle =
        (isShort ? theme.textTheme.bodyMedium : theme.textTheme.bodyLarge)
            ?.copyWith(
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
            );

    Widget buildArtwork(double maxHeight) {
      return AppImage(
        image: AppImageData.asset(data.image),
        height: maxHeight,
        width: double.infinity,
        borderRadius: BorderRadius.circular(12),
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.task_alt,
            size: maxHeight * 0.75,
            color: theme.colorScheme.primary,
          );
        },
      );
    }

    Widget buildCopy({required TextAlign align}) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: align == TextAlign.center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(data.title, softWrap: true, style: titleStyle, textAlign: align),
          SizedBox(height: isShort ? 8 : 12),
          Text(
            data.description,
            softWrap: true,
            style: descriptionStyle,
            textAlign: align,
            maxLines: 8,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Expanded (>840dp width & >550dp height): balanced horizontal 2-pane onboarding slide
        if (isExpanded) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 6,
                  child: buildArtwork(
                    (constraints.maxHeight * 0.85).clamp(240.0, 420.0),
                  ),
                ),
                const SizedBox(width: 40),
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: buildCopy(align: TextAlign.start),
                  ),
                ),
              ],
            ),
          );
        }

        final imageHeight = isShort
            ? (constraints.maxHeight * 0.44).clamp(110.0, 190.0)
            : (constraints.maxHeight * 0.54).clamp(180.0, 380.0);

        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 16.0 : 32.0,
            vertical: isShort ? 4.0 : 8.0,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - (isShort ? 8.0 : 16.0),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                buildArtwork(imageHeight),
                SizedBox(height: isShort ? 12 : 24),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 8.0 : 24.0,
                  ),
                  child: buildCopy(align: TextAlign.center),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
