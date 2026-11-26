import 'package:flutter/material.dart';

import '../models/moment.dart';
import '../models/mood.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../utils/geo_utils.dart';
import 'moment_image.dart';
import 'mood_chip.dart';

enum CaptureMediumFilter { all, photos, notes }

enum TimeframeFilter { past7Days, thisMonth, allTime }

class MapFilterState {
  const MapFilterState({
    this.searchQuery = '',
    this.radiusKm = 25.0,
    this.useRadiusFilter = false,
    this.moods = const {},
    this.medium = CaptureMediumFilter.all,
    this.timeframe = TimeframeFilter.allTime,
  });

  final String searchQuery;
  final double radiusKm;
  final bool useRadiusFilter;
  final Set<String> moods;
  final CaptureMediumFilter medium;
  final TimeframeFilter timeframe;

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      useRadiusFilter ||
      moods.isNotEmpty ||
      medium != CaptureMediumFilter.all ||
      timeframe != TimeframeFilter.allTime;

  MapFilterState copyWith({
    String? searchQuery,
    double? radiusKm,
    bool? useRadiusFilter,
    Set<String>? moods,
    CaptureMediumFilter? medium,
    TimeframeFilter? timeframe,
  }) {
    return MapFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      radiusKm: radiusKm ?? this.radiusKm,
      useRadiusFilter: useRadiusFilter ?? this.useRadiusFilter,
      moods: moods ?? this.moods,
      medium: medium ?? this.medium,
      timeframe: timeframe ?? this.timeframe,
    );
  }

  List<Moment> apply(List<Moment> allMoments, LocationSnapshot? currentLocation) {
    final now = DateTime.now();
    final q = searchQuery.trim().toLowerCase();

    return allMoments.where((m) {
      if (!m.hasLocation) return false;
      if (q.isNotEmpty) {
        final matchCaption = m.caption.toLowerCase().contains(q);
        final matchAddr = m.address?.toLowerCase().contains(q) ?? false;
        if (!matchCaption && !matchAddr) return false;
      }
      if (moods.isNotEmpty && !moods.contains(m.mood)) return false;
      if (medium == CaptureMediumFilter.photos && !m.hasPhoto) return false;
      if (medium == CaptureMediumFilter.notes && m.hasPhoto) return false;

      final localDate = m.createdAt.toLocal();
      if (timeframe == TimeframeFilter.past7Days) {
        if (now.difference(localDate).inDays > 7) return false;
      } else if (timeframe == TimeframeFilter.thisMonth) {
        if (localDate.year != now.year || localDate.month != now.month) {
          return false;
        }
      }

      if (useRadiusFilter && currentLocation != null) {
        final dist = GeoUtils.haversineDistanceKm(
          currentLocation.latitude,
          currentLocation.longitude,
          m.latitude!,
          m.longitude!,
        );
        if (dist > radiusKm) return false;
      }
      return true;
    }).toList();
  }
}

class MapFilterSheet extends StatefulWidget {
  const MapFilterSheet({
    super.key,
    required this.initialFilter,
    required this.allGeoMoments,
    this.currentLocation,
  });

  final MapFilterState initialFilter;
  final List<Moment> allGeoMoments;
  final LocationSnapshot? currentLocation;

  @override
  State<MapFilterSheet> createState() => _MapFilterSheetState();
}

class _MapFilterSheetState extends State<MapFilterSheet> {
  late MapFilterState _draft;
  late TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilter;
    _searchController = TextEditingController(text: _draft.searchQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetAll() {
    _searchController.clear();
    setState(() => _draft = const MapFilterState());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    final matched = _draft.apply(widget.allGeoMoments, widget.currentLocation);
    final photoCount = widget.allGeoMoments.where((m) => m.hasPhoto).length;
    final noteCount = widget.allGeoMoments.length - photoCount;

    Moment? closest;
    double? closestKm;
    if (widget.currentLocation != null && matched.isNotEmpty) {
      for (final m in matched) {
        final d = GeoUtils.haversineDistanceKm(
          widget.currentLocation!.latitude,
          widget.currentLocation!.longitude,
          m.latitude!,
          m.longitude!,
        );
        if (closestKm == null || d < closestKm) {
          closestKm = d;
          closest = m;
        }
      }
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.94,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        return Column(
          children: [
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Filter Moments', style: theme.textTheme.headlineMedium),
                            const SizedBox(height: 2),
                            Text(
                              'Pinpoint memories across your map',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _resetAll,
                        child: const Text('Reset All'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Search field
                  TextField(
                    controller: _searchController,
                    onChanged: (v) =>
                        setState(() => _draft = _draft.copyWith(searchQuery: v)),
                    decoration: InputDecoration(
                      hintText: 'Search caption or address...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _draft.searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(
                                  () => _draft = _draft.copyWith(searchQuery: ''),
                                );
                              },
                              icon: const Icon(Icons.close_rounded),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Discovery Radius
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: extra.softSurface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.radar_rounded,
                                size: 18, color: colorScheme.primary),
                            const SizedBox(width: 6),
                            Text('Discovery Radius',
                                style: theme.textTheme.titleSmall),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_draft.radiusKm.toStringAsFixed(1)} km',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Switch(
                              value: _draft.useRadiusFilter,
                              onChanged: widget.currentLocation == null
                                  ? null
                                  : (v) => setState(
                                        () => _draft =
                                            _draft.copyWith(useRadiusFilter: v),
                                      ),
                            ),
                          ],
                        ),
                        Slider(
                          value: _draft.radiusKm,
                          min: 0.5,
                          max: 25.0,
                          divisions: 49,
                          onChanged: widget.currentLocation == null
                              ? null
                              : (v) => setState(
                                    () => _draft = _draft.copyWith(
                                      radiusKm: v,
                                      useRadiusFilter: true,
                                    ),
                                  ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('0.5 km', style: theme.textTheme.bodySmall),
                            Text('12 km', style: theme.textTheme.bodySmall),
                            Text('25 km', style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Memory Moods multi-select
                  Row(
                    children: [
                      Text('Memory Moods', style: theme.textTheme.titleSmall),
                      const Spacer(),
                      Text(
                        '${_draft.moods.length} Selected',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final mood in MoodCatalog.all)
                        MoodChip(
                          label: mood.display,
                          showCheck: true,
                          selected: _draft.moods.contains(mood.key),
                          onTap: () {
                            final next = Set<String>.from(_draft.moods);
                            if (next.contains(mood.key)) {
                              next.remove(mood.key);
                            } else {
                              next.add(mood.key);
                            }
                            setState(() => _draft = _draft.copyWith(moods: next));
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Capture Medium
                  Text('Capture Medium', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: extra.softSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        _MediumOption(
                          title: 'All',
                          subtitle: '${widget.allGeoMoments.length} pins',
                          selected: _draft.medium == CaptureMediumFilter.all,
                          onTap: () => setState(
                            () => _draft =
                                _draft.copyWith(medium: CaptureMediumFilter.all),
                          ),
                        ),
                        _MediumOption(
                          title: 'Photos',
                          subtitle: '$photoCount pins',
                          selected: _draft.medium == CaptureMediumFilter.photos,
                          onTap: () => setState(
                            () => _draft =
                                _draft.copyWith(medium: CaptureMediumFilter.photos),
                          ),
                        ),
                        _MediumOption(
                          title: 'Notes',
                          subtitle: '$noteCount pins',
                          selected: _draft.medium == CaptureMediumFilter.notes,
                          onTap: () => setState(
                            () => _draft =
                                _draft.copyWith(medium: CaptureMediumFilter.notes),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Timeframe
                  Text('Timeframe', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      MoodChip(
                        label: 'Past 7 Days',
                        selected: _draft.timeframe == TimeframeFilter.past7Days,
                        onTap: () => setState(
                          () => _draft = _draft.copyWith(
                            timeframe: TimeframeFilter.past7Days,
                          ),
                        ),
                      ),
                      MoodChip(
                        label: 'This Month',
                        selected: _draft.timeframe == TimeframeFilter.thisMonth,
                        onTap: () => setState(
                          () => _draft = _draft.copyWith(
                            timeframe: TimeframeFilter.thisMonth,
                          ),
                        ),
                      ),
                      MoodChip(
                        label: 'All Time',
                        selected: _draft.timeframe == TimeframeFilter.allTime,
                        onTap: () => setState(
                          () => _draft = _draft.copyWith(
                            timeframe: TimeframeFilter.allTime,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Closest match preview
                  if (closest != null && closestKm != null) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: extra.softSurface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: closest.hasPhoto
                                ? MomentImage(
                                    photoPath: closest.photoPath,
                                    photoUrl: closest.photoUrl,
                                    borderRadius: 10,
                                  )
                                : Container(
                                    decoration: BoxDecoration(
                                      color: AppTheme.resolveTextCardColor(
                                        closest.color,
                                      ).background,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      MoodCatalog.byKey(closest.mood)?.emoji ?? '✨',
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  closest.caption,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Closest match • ${GeoUtils.formatDistance(closestKm)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Footer bar with live count & Cancel / Apply
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                boxShadow: AppTheme.cardShadows(context),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: colorScheme.tertiary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Found ${matched.length} ${matched.length == 1 ? 'moment' : 'moments'}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(context).pop(_draft),
                          icon: const Icon(Icons.filter_list_rounded, size: 18),
                          label: Text('Apply Filters (${matched.length})'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MediumOption extends StatelessWidget {
  const _MediumOption({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colorScheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected ? AppTheme.cardShadows(context) : null,
          ),
          child: Column(
            children: [
              Text(
                title,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? colorScheme.primary : colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.labelSmall?.copyWith(color: extra.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
