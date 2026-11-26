import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../controllers/app_state_controllers.dart';
import '../controllers/auth_controller.dart';
import '../controllers/moments_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/common_cards.dart';
import '../widgets/state_views.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.authController,
    required this.momentsController,
    required this.connectivityController,
    required this.themeController,
  });

  final AuthController authController;
  final MomentsController momentsController;
  final ConnectivityController connectivityController;
  final ThemeController themeController;

  Future<void> _syncNow(BuildContext context) async {
    final summary = await momentsController.syncNow();
    if (!context.mounted) return;
    final message = summary.skippedOffline
        ? 'You are offline. Sync will run when back online.'
        : (summary.errorMessage ??
            'Synced: ${summary.pushed} uploaded, ${summary.pulled} fetched.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log Out?'),
        content: const Text(
          'Your session token and local cached moments will be cleared from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await authController.logout();
    momentsController.clearInMemory();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        authController,
        momentsController,
        connectivityController,
        themeController,
      ]),
      builder: (context, _) {
        final username = authController.username ?? 'Journaler';
        final initial = username.trim().isNotEmpty
            ? username.trim()[0].toUpperCase()
            : 'J';
        final isDark = themeController.isDarkEffective(context);

        return Scaffold(
          appBar: AppTopBar(
            title: 'Profile',
            networkKind: connectivityController.networkKind,
            username: username,
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 108),
            children: [
              // Profile header card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: extra.cardBorder, width: 1.2),
                  boxShadow: AppTheme.cardShadows(context),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: colorScheme.primaryContainer,
                      child: Text(
                        initial,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(username, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: extra.softSurface,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          _StatItem(
                            value: '${momentsController.totalCount}',
                            label: 'Moments',
                          ),
                          _StatItem(
                            value: '${momentsController.uniqueLocationsCount}',
                            label: 'Locations',
                          ),
                          _StatItem(
                            value: '${momentsController.unsyncedCount}',
                            label: 'Unsynced',
                            accent: momentsController.unsyncedCount > 0
                                ? colorScheme.primary
                                : colorScheme.tertiary,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Settings & Diagnostics
              Text('Settings & Diagnostics', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 12),
              MenuCard(
                icon: Icons.smartphone_rounded,
                title: 'Device Info',
                subtitle: 'Hardware, OS version, and platform details',
                onTap: () => context.push('/diagnostics/device'),
              ),
              const SizedBox(height: 10),
              MenuCard(
                icon: Icons.wifi_tethering_rounded,
                title: 'Network Status',
                subtitle: 'Live connectivity monitor',
                iconBackground: colorScheme.secondaryContainer,
                iconColor: colorScheme.secondary,
                onTap: () => context.push('/diagnostics/network'),
              ),
              const SizedBox(height: 10),
              MenuCard(
                icon: Icons.sensors_rounded,
                title: 'Sensor Test',
                subtitle: 'Live accelerometer X, Y, Z & stability meter',
                iconBackground: colorScheme.tertiaryContainer,
                iconColor: colorScheme.onTertiaryContainer,
                onTap: () => context.push('/diagnostics/sensor'),
              ),
              const SizedBox(height: 10),
              MenuCard(
                icon: Icons.shield_outlined,
                title: 'Private Vault',
                subtitle: 'Secure storage, PIN & server URL config',
                iconBackground: colorScheme.primary,
                iconColor: colorScheme.onPrimary,
                onTap: () => context.push('/vault'),
              ),
              const SizedBox(height: 22),

              // Appearance & Sync actions
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: extra.cardBorder, width: 1.2),
                  boxShadow: AppTheme.cardShadows(context),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text('Dark Mode', style: theme.textTheme.titleMedium),
                  subtitle: Text(
                    'Follows system by default',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: isDark,
                  onChanged: (v) => themeController.setDarkMode(v),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: momentsController.isSyncing
                    ? null
                    : () => _syncNow(context),
                icon: momentsController.isSyncing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.sync_rounded, size: 18),
                label: Text(momentsController.isSyncing ? 'Syncing...' : 'Sync now'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                icon: Icon(Icons.logout_rounded, size: 18, color: colorScheme.error),
                label: Text(
                  'Log Out',
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatItem extends StatelessWidget {
  const _StatItem({
    required this.value,
    required this.label,
    this.accent,
  });

  final String value;
  final String label;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(color: accent),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
