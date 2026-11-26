import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/app_state_controllers.dart';
import '../controllers/auth_controller.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../models/mood.dart';
import '../theme/app_theme.dart';
import '../utils/geo_utils.dart';
import '../widgets/moment_cards.dart';
import '../widgets/mood_chip.dart';
import '../widgets/state_views.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.momentsController,
    required this.connectivityController,
    required this.authController,
    this.onCaptureTap,
  });

  final MomentsController momentsController;
  final ConnectivityController connectivityController;
  final AuthController authController;
  final VoidCallback? onCaptureTap;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Future<void> _confirmDelete(Moment moment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Moment?'),
        content: const Text(
          'This moment will be removed from your journal and synced when online.',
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
  }

  Future<void> _onRefresh() async {
    final summary = await widget.momentsController.syncNow();
    if (!mounted) return;
    if (summary.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(summary.errorMessage!)),
      );
    }
  }

  double? _distanceFor(Moment moment) {
    final loc = widget.momentsController.currentLocation;
    if (loc == null || !moment.hasLocation) return null;
    return GeoUtils.haversineDistanceKm(
      loc.latitude,
      loc.longitude,
      moment.latitude!,
      moment.longitude!,
    );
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
        final ctrl = widget.momentsController;
        final moments = ctrl.filteredMoments;
        final city = ctrl.currentLocation?.city;

        return Scaffold(
          appBar: AppTopBar(
            title: 'Capture Your Moment',
            networkKind: widget.connectivityController.networkKind,
            username: widget.authController.username,
          ),
          body: RefreshIndicator(
            onRefresh: _onRefresh,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                // Mood filter chips
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 52,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      children: [
                        MoodChip(
                          label: 'All Moments',
                          selected: ctrl.selectedMood == null,
                          onTap: () => ctrl.selectMood(null),
                        ),
                        const SizedBox(width: 8),
                        for (final mood in MoodCatalog.all) ...[
                          MoodChip(
                            label: mood.display,
                            selected: ctrl.selectedMood == mood.key,
                            onTap: () => ctrl.selectMood(mood.key),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ),

                // Journal Stream header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: Row(
                      children: [
                        Text('Journal Stream', style: theme.textTheme.headlineSmall),
                        const SizedBox(width: 10),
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
                            '${moments.length} ${moments.length == 1 ? 'entry' : 'entries'}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (city != null && city.isNotEmpty)
                          Flexible(
                            child: Text(
                              city,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: extra.muted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                // Content state
                if (ctrl.isLoading && moments.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: LoadingState(label: 'Loading your moments...'),
                  )
                else if (ctrl.errorMessage != null && moments.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: ErrorState(
                      message: ctrl.errorMessage!,
                      onRetry: () => ctrl.loadLocal(),
                    ),
                  )
                else if (moments.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.photo_camera_outlined,
                      title: ctrl.selectedMood == null
                          ? 'No moments yet — capture your first one'
                          : 'No moments in this mood yet',
                      subtitle: ctrl.selectedMood == null
                          ? 'This scrapbook is waiting for your laughter, daily epiphanies, and quiet cups of coffee.'
                          : 'Try another mood filter or capture a new moment.',
                      actionLabel: ctrl.selectedMood == null
                          ? 'Capture First Moment'
                          : 'Show All Moments',
                      onAction: ctrl.selectedMood == null
                          ? (widget.onCaptureTap ?? () => context.push('/new'))
                          : () => ctrl.selectMood(null),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 108),
                    sliver: SliverList.separated(
                      itemCount: moments.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 18),
                      itemBuilder: (context, index) {
                        final moment = moments[index];
                        final distance = _distanceFor(moment);
                        void openDetail() {
                          if (moment.localId != null) {
                            context.push('/detail/${moment.localId}', extra: moment);
                          }
                        }

                        if (moment.hasPhoto) {
                          return PolaroidCard(
                            moment: moment,
                            distanceKm: distance,
                            onTap: openDetail,
                            onDelete: () => _confirmDelete(moment),
                          );
                        }
                        return TextMomentCard(
                          moment: moment,
                          distanceKm: distance,
                          onTap: openDetail,
                          onDelete: () => _confirmDelete(moment),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
