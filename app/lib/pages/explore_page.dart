import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/app_state_controllers.dart';
import '../controllers/auth_controller.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../models/mood.dart';
import '../theme/app_theme.dart';
import '../widgets/moment_cards.dart';
import '../widgets/mood_chip.dart';
import '../widgets/state_views.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.exploreController,
    required this.connectivityController,
    required this.authController,
  });

  final ExploreController exploreController;
  final ConnectivityController connectivityController;
  final AuthController authController;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    if (widget.exploreController.allItems.isEmpty) {
      widget.exploreController.refresh();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final current = _scrollController.position.pixels;
    if (current >= maxScroll - 240) {
      widget.exploreController.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.exploreController,
        widget.connectivityController,
        widget.authController,
      ]),
      builder: (context, _) {
        final ctrl = widget.exploreController;
        final items = ctrl.filteredItems;
        final leftColumn = <Moment>[];
        final rightColumn = <Moment>[];
        for (var i = 0; i < items.length; i++) {
          if (i.isEven) {
            leftColumn.add(items[i]);
          } else {
            rightColumn.add(items[i]);
          }
        }

        return Scaffold(
          appBar: AppTopBar(
            title: 'Explore',
            networkKind: widget.connectivityController.networkKind,
            username: widget.authController.username,
          ),
          body: RefreshIndicator(
            onRefresh: ctrl.refresh,
            child: ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 108),
              children: [
                // Search bar
                TextField(
                  controller: _searchController,
                  onChanged: ctrl.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search community moments, moods...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: ctrl.searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              ctrl.setSearchQuery('');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 12),

                // Mood filter chips
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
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

                // Offline / error card (keeps showing last loaded items)
                if (ctrl.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: colorScheme.error.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                      boxShadow: AppTheme.cardShadows(context),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.cloud_off_rounded,
                                color: colorScheme.error,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Couldn't connect. Check your internet",
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Public community moments require an active connection. Your local journal is safe.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              onPressed: ctrl.dismissError,
                              child: const Text('Dismiss'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                ),
                                onPressed: ctrl.refresh,
                                icon: const Icon(Icons.refresh_rounded, size: 17),
                                label: const Text('Retry Connection'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                // Section header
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
                    Text('Community Moments', style: theme.textTheme.headlineSmall),
                    const Spacer(),
                    Text(
                      '${items.length} ${items.length == 1 ? 'moment' : 'moments'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (ctrl.isLoading && items.isEmpty)
                  const LoadingState(label: 'Loading community moments...')
                else if (items.isEmpty)
                  EmptyState(
                    icon: Icons.explore_outlined,
                    title: 'No public moments found',
                    subtitle: ctrl.searchQuery.isNotEmpty || ctrl.selectedMood != null
                        ? 'Try clearing your search or mood filter.'
                        : 'Pull down to refresh or share a moment from your journal.',
                    actionLabel: ctrl.searchQuery.isNotEmpty || ctrl.selectedMood != null
                        ? 'Clear Filters'
                        : 'Refresh',
                    onAction: () {
                      if (ctrl.searchQuery.isNotEmpty || ctrl.selectedMood != null) {
                        _searchController.clear();
                        ctrl.setSearchQuery('');
                        ctrl.selectMood(null);
                      } else {
                        ctrl.refresh();
                      }
                    },
                  )
                else ...[
                  // 2-column masonry grid
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            for (final moment in leftColumn) ...[
                              _buildExploreCard(context, moment),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          children: [
                            for (final moment in rightColumn) ...[
                              _buildExploreCard(context, moment),
                              const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (ctrl.isLoadingMore)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (!ctrl.hasMore)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: colorScheme.secondaryContainer,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.camera_outlined,
                              color: colorScheme.secondary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "You're caught up!",
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Snap a new moment to share with the community.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: extra.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildExploreCard(BuildContext context, Moment moment) {
    void openReadOnly() => context.push('/explore/detail', extra: moment);
    if (moment.hasPhoto) {
      return PolaroidCard(
        moment: moment,
        compact: true,
        onTap: openReadOnly,
      );
    }
    return TextMomentCard(
      moment: moment,
      compact: true,
      onTap: openReadOnly,
    );
  }
}
