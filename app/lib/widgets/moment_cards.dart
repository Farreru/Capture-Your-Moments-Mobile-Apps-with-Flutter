import 'package:flutter/material.dart';

import '../models/moment.dart';
import '../models/mood.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/geo_utils.dart';
import 'moment_image.dart';
import 'mood_chip.dart';

class PolaroidCard extends StatelessWidget {
  const PolaroidCard({
    super.key,
    required this.moment,
    this.distanceKm,
    this.onTap,
    this.onDelete,
    this.compact = false,
  });

  final Moment moment;
  final double? distanceKm;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);
    final mood = MoodCatalog.byKey(moment.mood);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: extra.cardBorder, width: 1),
          boxShadow: AppTheme.cardShadows(context),
        ),
        padding: EdgeInsets.fromLTRB(
          compact ? 8 : 10,
          compact ? 8 : 10,
          compact ? 8 : 10,
          compact ? 14 : 24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 4 / 5,
                  child: MomentImage(
                    photoPath: moment.photoPath,
                    photoUrl: moment.photoUrl,
                    borderRadius: 12,
                  ),
                ),
                if (!moment.isSynced)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Tooltip(
                      message: 'Not synced',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: colorScheme.inverseSurface.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.cloud_off_rounded,
                              size: 13,
                              color: colorScheme.onInverseSurface,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Not synced',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onInverseSurface,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: compact ? 10 : 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    moment.caption,
                    maxLines: compact ? 2 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: compact
                        ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)
                        : theme.textTheme.headlineSmall,
                  ),
                ),
                if (onDelete != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: extra.muted),
                    onPressed: onDelete,
                    tooltip: 'Delete moment',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MoodBadge(
                  label: mood?.display ?? MoodCatalog.displayFor(moment.mood),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule_rounded, size: 13, color: extra.muted),
                    const SizedBox(width: 4),
                    Text(
                      Formatters.formatRelativeDate(moment.createdAt),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
            ),
            if (moment.username != null && moment.username!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '@${moment.username}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
              ),
            ],
            if (!compact && (moment.address != null && moment.address!.isNotEmpty || distanceKm != null)) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 15, color: colorScheme.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _locationLine(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _locationLine() {
    final parts = <String>[];
    if (moment.address != null && moment.address!.isNotEmpty) {
      parts.add(moment.address!);
    }
    if (distanceKm != null) {
      parts.add(GeoUtils.formatDistance(distanceKm!));
    }
    return parts.join(' • ');
  }
}

class TextMomentCard extends StatelessWidget {
  const TextMomentCard({
    super.key,
    required this.moment,
    this.distanceKm,
    this.onTap,
    this.onDelete,
    this.compact = false,
  });

  final Moment moment;
  final double? distanceKm;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AppTheme.resolveTextCardColor(moment.color);
    final mood = MoodCatalog.byKey(moment.mood);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              palette.background,
              palette.background.withValues(alpha: 0.82),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppTheme.cardShadows(context),
        ),
        padding: EdgeInsets.all(compact ? 14 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: palette.foreground.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    mood?.display ?? MoodCatalog.displayFor(moment.mood),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: palette.foreground,
                    ),
                  ),
                ),
                const Spacer(),
                if (!moment.isSynced)
                  Tooltip(
                    message: 'Not synced',
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.cloud_off_rounded,
                        size: 16,
                        color: palette.foreground.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                if (onDelete != null)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: palette.foreground.withValues(alpha: 0.8),
                    ),
                    onPressed: onDelete,
                    tooltip: 'Delete moment',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                  ),
              ],
            ),
            SizedBox(height: compact ? 14 : 20),
            Text(
              '“${moment.caption}”',
              maxLines: compact ? 5 : 8,
              overflow: TextOverflow.ellipsis,
              style: (compact
                      ? theme.textTheme.titleMedium
                      : theme.textTheme.headlineMedium)
                  ?.copyWith(
                color: palette.foreground,
                fontWeight: FontWeight.w800,
                height: 1.32,
              ),
            ),
            SizedBox(height: compact ? 14 : 22),
            if (moment.username != null && moment.username!.isNotEmpty) ...[
              Text(
                '@${moment.username}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: palette.foreground.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: 4),
            ],
            if (!compact && (moment.address != null && moment.address!.isNotEmpty || distanceKm != null)) ...[
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 14,
                    color: palette.foreground.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      [
                        if (moment.address != null && moment.address!.isNotEmpty)
                          moment.address!,
                        if (distanceKm != null) GeoUtils.formatDistance(distanceKm!),
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: palette.foreground.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 13,
                  color: palette.foreground.withValues(alpha: 0.78),
                ),
                const SizedBox(width: 4),
                Text(
                  Formatters.formatRelativeDate(moment.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.foreground.withValues(alpha: 0.78),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
