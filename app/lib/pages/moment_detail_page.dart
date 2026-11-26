import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../models/mood.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/geo_utils.dart';
import '../utils/validators.dart';
import '../widgets/moment_image.dart';
import '../widgets/mood_chip.dart';

class MomentDetailPage extends StatefulWidget {
  const MomentDetailPage({
    super.key,
    required this.initialMoment,
    required this.momentsController,
    this.readOnly = false,
  });

  final Moment initialMoment;
  final MomentsController momentsController;
  final bool readOnly;

  @override
  State<MomentDetailPage> createState() => _MomentDetailPageState();
}

class _MomentDetailPageState extends State<MomentDetailPage> {
  late Moment _moment;

  @override
  void initState() {
    super.initState();
    _moment = widget.initialMoment;
  }

  Moment get _currentMoment {
    if (!widget.readOnly && _moment.localId != null) {
      return widget.momentsController.findByLocalId(_moment.localId!) ?? _moment;
    }
    return _moment;
  }

  Future<void> _openEditSheet(Moment moment) async {
    final formKey = GlobalKey<FormState>();
    final captionCtrl = TextEditingController(text: moment.caption);
    var selectedMood = moment.mood;
    var isPublic = moment.isPublic;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final theme = Theme.of(context);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Edit Moment', style: theme.textTheme.headlineSmall),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: captionCtrl,
                      maxLines: 3,
                      maxLength: 280,
                      decoration: const InputDecoration(
                        labelText: 'Caption',
                      ),
                      validator: Validators.validateCaption,
                    ),
                    const SizedBox(height: 12),
                    Text('Mood', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mood in MoodCatalog.all)
                          MoodChip(
                            label: mood.display,
                            selected: selectedMood == mood.key,
                            onTap: () =>
                                setSheetState(() => selectedMood = mood.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Share to Explore'),
                      value: isPublic,
                      onChanged: (v) => setSheetState(() => isPublic = v),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        if (!(formKey.currentState?.validate() ?? false)) return;
                        Navigator.of(sheetContext).pop(true);
                      },
                      child: const Text('Save Changes'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    final newCaption = captionCtrl.text.trim();
    captionCtrl.dispose();

    if (updated != true || !mounted) return;

    final saved = await widget.momentsController.editMoment(
      moment: moment,
      caption: newCaption,
      mood: selectedMood,
      isPublic: isPublic,
    );
    if (!mounted) return;
    setState(() => _moment = saved);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Moment updated')),
    );
  }

  Future<void> _confirmDelete(Moment moment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Moment?'),
        content: const Text(
          'This moment will be removed from your journal.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.momentsController.deleteMoment(moment);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Moment deleted')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.momentsController,
      builder: (context, _) {
        final moment = _currentMoment;
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        final extra = AppTheme.extraOf(context);
        final currentLoc = widget.momentsController.currentLocation;
        final distanceKm = (currentLoc != null && moment.hasLocation)
            ? GeoUtils.haversineDistanceKm(
                currentLoc.latitude,
                currentLoc.longitude,
                moment.latitude!,
                moment.longitude!,
              )
            : null;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Moment Detail'),
            actions: [
              if (!widget.readOnly)
                IconButton(
                  onPressed: () => _confirmDelete(moment),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete moment',
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              // Large Polaroid or Text Card
              if (moment.hasPhoto)
                _buildLargePolaroid(context, moment)
              else
                _buildLargeTextCard(context, moment),

              // Location Spotted card with real mini FlutterMap
              if (moment.hasLocation) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: extra.cardBorder, width: 1.2),
                    boxShadow: AppTheme.cardShadows(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.location_on_outlined,
                              color: colorScheme.primary, size: 20),
                          const SizedBox(width: 6),
                          Text('Location Spotted', style: theme.textTheme.titleMedium),
                          const Spacer(),
                          if (distanceKm != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                GeoUtils.formatDistance(distanceKm),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onSecondaryContainer,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 165,
                          child: Stack(
                            children: [
                              FlutterMap(
                                options: MapOptions(
                                  initialCenter: LatLng(
                                    moment.latitude!,
                                    moment.longitude!,
                                  ),
                                  initialZoom: 15,
                                  interactionOptions: const InteractionOptions(
                                    flags: InteractiveFlag.none,
                                  ),
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName:
                                        ApiConfig.mapUserAgentPackageName,
                                  ),
                                  MarkerLayer(
                                    markers: [
                                      Marker(
                                        point: LatLng(
                                          moment.latitude!,
                                          moment.longitude!,
                                        ),
                                        width: 44,
                                        height: 44,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: colorScheme.primary,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: colorScheme.onPrimary,
                                              width: 2.5,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.photo_camera_rounded,
                                            size: 20,
                                            color: colorScheme.onPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const RichAttributionWidget(
                                    attributions: [
                                      TextSourceAttribution(
                                        '© OpenStreetMap contributors',
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              Positioned(
                                right: 10,
                                bottom: 10,
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                  ),
                                  onPressed: () => context.go(
                                    '/map?lat=${moment.latitude}&lng=${moment.longitude}',
                                  ),
                                  icon: const Icon(Icons.map_outlined, size: 16),
                                  label: const Text('View on Map'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        moment.address ??
                            Formatters.formatCoordinates(
                              moment.latitude!,
                              moment.longitude!,
                            ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (moment.address != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          Formatters.formatCoordinates(
                            moment.latitude!,
                            moment.longitude!,
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // Details card (deviceInfo, full local date/time, sync status)
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: extra.cardBorder, width: 1.2),
                  boxShadow: AppTheme.cardShadows(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 18, color: colorScheme.secondary),
                        const SizedBox(width: 8),
                        Text('Details', style: theme.textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.smartphone_rounded,
                      title: 'Device',
                      value: moment.deviceInfo ?? 'Unknown device',
                    ),
                    const SizedBox(height: 10),
                    _DetailRow(
                      icon: Icons.calendar_today_rounded,
                      title: 'Captured',
                      value: Formatters.formatFullLocalDateTime(moment.createdAt),
                    ),
                    if (!widget.readOnly) ...[
                      const SizedBox(height: 10),
                      _DetailRow(
                        icon: moment.isSynced
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_upload_outlined,
                        title: 'Sync Status',
                        value: moment.isSynced ? 'Synced' : 'Waiting to sync',
                        accentColor: moment.isSynced
                            ? colorScheme.tertiary
                            : colorScheme.primary,
                      ),
                    ],
                  ],
                ),
              ),

              if (!widget.readOnly) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _confirmDelete(moment),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Delete'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openEditSheet(moment),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit Moment'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildLargePolaroid(BuildContext context, Moment moment) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: extra.cardBorder, width: 1.2),
        boxShadow: AppTheme.cardShadows(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 5,
            child: MomentImage(
              photoPath: moment.photoPath,
              photoUrl: moment.photoUrl,
              borderRadius: 14,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              MoodBadge(label: MoodCatalog.displayFor(moment.mood)),
              const Spacer(),
              Text(
                Formatters.formatRelativeDate(moment.createdAt),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            moment.caption,
            style: theme.textTheme.headlineSmall,
          ),
          if (moment.username != null && moment.username!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Shared by @${moment.username}',
              style: theme.textTheme.labelMedium?.copyWith(color: extra.muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLargeTextCard(BuildContext context, Moment moment) {
    final theme = Theme.of(context);
    final palette = AppTheme.resolveTextCardColor(moment.color);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.background,
            palette.background.withValues(alpha: 0.84),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadows(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  MoodCatalog.displayFor(moment.mood),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: palette.foreground,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                Formatters.formatRelativeDate(moment.createdAt),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.foreground.withValues(alpha: 0.82),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            '“${moment.caption}”',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w800,
              height: 1.35,
            ),
          ),
          if (moment.username != null && moment.username!.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Shared by @${moment.username}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: palette.foreground.withValues(alpha: 0.85),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.title,
    required this.value,
    this.accentColor,
  });

  final IconData icon;
  final String title;
  final String value;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: extra.softSurface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: (accentColor ?? colorScheme.primary).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 18,
              color: accentColor ?? colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodySmall),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: accentColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
