import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../controllers/app_state_controllers.dart';
import '../controllers/auth_controller.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../models/mood.dart';
import '../services/exceptions.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/map_filter_sheet.dart';
import '../widgets/moment_image.dart';
import '../widgets/mood_chip.dart';
import '../widgets/state_views.dart';

class MomentMapPage extends StatefulWidget {
  const MomentMapPage({
    super.key,
    required this.momentsController,
    required this.connectivityController,
    required this.authController,
    required this.locationService,
    this.initialFocus,
  });

  final MomentsController momentsController;
  final ConnectivityController connectivityController;
  final AuthController authController;
  final LocationService locationService;
  final LatLng? initialFocus;

  @override
  State<MomentMapPage> createState() => _MomentMapPageState();
}

class _MomentMapPageState extends State<MomentMapPage>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final AnimationController _pulseController;

  MapFilterState _filter = const MapFilterState();
  Moment? _selectedMoment;
  LocationSnapshot? _location;
  bool _isUpdatingPosition = false;
  bool _liveTracking = false;
  String? _locationError;
  StreamSubscription<Position>? _positionSub;

  static const LatLng _defaultCenter = LatLng(-6.2088, 106.8456);

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _location = widget.momentsController.currentLocation;
    if (_location == null) {
      _updatePosition(moveCamera: widget.initialFocus == null);
    }
  }

  @override
  void didUpdateWidget(covariant MomentMapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFocus != null &&
        widget.initialFocus != oldWidget.initialFocus) {
      _mapController.move(widget.initialFocus!, 15.5);
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _pulseController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _updatePosition({bool moveCamera = true}) async {
    setState(() {
      _isUpdatingPosition = true;
      _locationError = null;
    });
    try {
      final snapshot = await widget.locationService.getCurrentSnapshot();
      if (!mounted) return;
      setState(() => _location = snapshot);
      if (moveCamera) {
        _mapController.move(LatLng(snapshot.latitude, snapshot.longitude), 15);
      }
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() => _locationError = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _locationError = 'Could not update GPS position.');
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPosition = false);
      }
    }
  }

  void _toggleLiveTracking(bool enabled) {
    _positionSub?.cancel();
    _positionSub = null;
    setState(() => _liveTracking = enabled);
    if (!enabled) return;

    _positionSub = widget.locationService.getPositionStream().listen(
      (pos) async {
        final geo = await widget.locationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
        if (!mounted) return;
        setState(() {
          _location = LocationSnapshot(
            latitude: pos.latitude,
            longitude: pos.longitude,
            accuracyMeters: pos.accuracy,
            address: geo.address ?? _location?.address,
            city: geo.city ?? _location?.city,
            timestamp: DateTime.now(),
          );
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _liveTracking = false);
      },
    );
  }

  Future<void> _openFilterSheet(List<Moment> geoMoments) async {
    final result = await showModalBottomSheet<MapFilterState>(
      context: context,
      isScrollControlled: true,
      builder: (_) => MapFilterSheet(
        initialFilter: _filter,
        allGeoMoments: geoMoments,
        currentLocation: _location,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _filter = result;
        _selectedMoment = null;
      });
    }
  }

  LatLng _initialCenter(List<Moment> moments) {
    if (widget.initialFocus != null) return widget.initialFocus!;
    if (_location != null) {
      return LatLng(_location!.latitude, _location!.longitude);
    }
    if (moments.isNotEmpty) {
      return LatLng(moments.first.latitude!, moments.first.longitude!);
    }
    return _defaultCenter;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.momentsController,
        widget.connectivityController,
        widget.authController,
      ]),
      builder: (context, _) {
        final geoMoments = widget.momentsController.allMoments
            .where((m) => m.hasLocation)
            .toList();
        final visibleMoments = _filter.apply(geoMoments, _location);

        return Scaffold(
          appBar: AppTopBar(
            title: 'Moment Map',
            networkKind: widget.connectivityController.networkKind,
            username: widget.authController.username,
          ),
          body: Stack(
            children: [
              // Interactive OSM FlutterMap
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _initialCenter(visibleMoments),
                  initialZoom: 13.5,
                  onTap: (_, _) {
                    if (_selectedMoment != null) {
                      setState(() => _selectedMoment = null);
                    }
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: ApiConfig.mapUserAgentPackageName,
                  ),
                  MarkerLayer(
                    markers: [
                      // Pulsing current location marker
                      if (_location != null)
                        Marker(
                          point: LatLng(_location!.latitude, _location!.longitude),
                          width: 48,
                          height: 48,
                          child: AnimatedBuilder(
                            animation: _pulseController,
                            builder: (_, _) {
                              final scale = 0.7 + (_pulseController.value * 0.5);
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Transform.scale(
                                    scale: scale,
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary
                                            .withValues(alpha: 0.25),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 16,
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colorScheme.onPrimary,
                                        width: 2.5,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      // Moment markers
                      for (final m in visibleMoments)
                        Marker(
                          point: LatLng(m.latitude!, m.longitude!),
                          width: 54,
                          height: 54,
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedMoment = m),
                            child: _MomentMapPin(
                              moment: m,
                              selected: _selectedMoment?.localId == m.localId,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),

              // Mood quick-filter chips at top
              Positioned(
                top: 12,
                left: 0,
                right: 64,
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      MoodChip(
                        label: 'All Moments',
                        selected: _filter.moods.isEmpty,
                        onTap: () => setState(
                          () => _filter = _filter.copyWith(moods: {}),
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final mood in MoodCatalog.all) ...[
                        MoodChip(
                          label: mood.display,
                          selected: _filter.moods.length == 1 &&
                              _filter.moods.contains(mood.key),
                          onTap: () => setState(
                            () => _filter = _filter.copyWith(moods: {mood.key}),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
              ),

              // Filter & Recenter buttons on top-right
              Positioned(
                top: 12,
                right: 12,
                child: Column(
                  children: [
                    _MapActionButton(
                      icon: Icons.tune_rounded,
                      badge: _filter.hasActiveFilters,
                      tooltip: 'Filter & Search',
                      onTap: () => _openFilterSheet(geoMoments),
                    ),
                    const SizedBox(height: 10),
                    _MapActionButton(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Recenter to GPS',
                      onTap: () {
                        if (_location != null) {
                          _mapController.move(
                            LatLng(_location!.latitude, _location!.longitude),
                            15,
                          );
                        } else {
                          _updatePosition(moveCamera: true);
                        }
                      },
                    ),
                  ],
                ),
              ),

              // Floating mini card when marker tapped
              if (_selectedMoment != null)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 220,
                  child: _FloatingMomentCard(
                    moment: _selectedMoment!,
                    onTap: () {
                      final m = _selectedMoment!;
                      if (m.localId != null) {
                        context.push('/detail/${m.localId}', extra: m);
                      }
                    },
                    onClose: () => setState(() => _selectedMoment = null),
                  ),
                ),

              // Draggable bottom sheet: Current GPS Position
              DraggableScrollableSheet(
                initialChildSize: 0.27,
                minChildSize: 0.16,
                maxChildSize: 0.52,
                builder: (context, scrollController) {
                  return Container(
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(28),
                      ),
                      boxShadow: AppTheme.cardShadows(context),
                    ),
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 96),
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: colorScheme.outlineVariant,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.explore_outlined,
                                color: colorScheme.primary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Current GPS Position',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            if (_location != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.tertiaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '±${_location!.accuracyMeters.toStringAsFixed(1)}m GPS Fix',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_locationError != null)
                          Text(
                            _locationError!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.error,
                            ),
                          )
                        else if (_location != null) ...[
                          Text(
                            Formatters.formatCoordinates(
                              _location!.latitude,
                              _location!.longitude,
                            ),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: extra.softSurface,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.location_on_outlined,
                                    color: colorScheme.primary, size: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Resolved Street Address',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                      Text(
                                        _location!.address ?? 'Resolving address...',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else
                          Text(
                            'Tap "Update position" to fetch your GPS fix.',
                            style: theme.textTheme.bodySmall,
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _location != null
                                    ? 'Last updated ${Formatters.formatShortTime(_location!.timestamp)}'
                                    : 'No GPS fix yet',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: _isUpdatingPosition
                                  ? null
                                  : () => _updatePosition(moveCamera: true),
                              icon: _isUpdatingPosition
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 16),
                              label: const Text('Update position'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Live GPS tracking',
                              style: theme.textTheme.titleSmall),
                          subtitle: Text(
                            'Auto-update every 10 meters',
                            style: theme.textTheme.bodySmall,
                          ),
                          value: _liveTracking,
                          onChanged: _toggleLiveTracking,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MomentMapPin extends StatelessWidget {
  const _MomentMapPin({required this.moment, required this.selected});

  final Moment moment;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = AppTheme.resolveTextCardColor(moment.color);
    final emoji = MoodCatalog.byKey(moment.mood)?.emoji ?? '✨';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: selected ? colorScheme.primary : colorScheme.surface,
        shape: BoxShape.circle,
        boxShadow: AppTheme.cardShadows(context),
      ),
      child: moment.hasPhoto
          ? ClipOval(
              child: MomentImage(
                photoPath: moment.photoPath,
                photoUrl: moment.photoUrl,
                borderRadius: 999,
              ),
            )
          : Container(
              decoration: BoxDecoration(
                color: palette.background,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(emoji, style: const TextStyle(fontSize: 20)),
            ),
    );
  }
}

class _MapActionButton extends StatelessWidget {
  const _MapActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Stack(
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, color: colorScheme.onSurface, size: 22),
            ),
            if (badge)
              Positioned(
                right: 9,
                top: 9,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FloatingMomentCard extends StatelessWidget {
  const _FloatingMomentCard({
    required this.moment,
    required this.onTap,
    required this.onClose,
  });

  final Moment moment;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: AppTheme.cardShadows(context),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: moment.hasPhoto
                  ? MomentImage(
                      photoPath: moment.photoPath,
                      photoUrl: moment.photoUrl,
                      borderRadius: 12,
                    )
                  : Container(
                      decoration: BoxDecoration(
                        color: AppTheme.resolveTextCardColor(moment.color)
                            .background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        MoodCatalog.byKey(moment.mood)?.emoji ?? '✨',
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (moment.address != null && moment.address!.isNotEmpty)
                    Text(
                      moment.address!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  Text(
                    moment.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Formatters.formatRelativeDate(moment.createdAt),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close_rounded, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
