import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../services/connectivity_service.dart';
import '../services/device_info_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/geo_utils.dart';
import '../widgets/common_cards.dart';
import '../widgets/state_views.dart';

// 6a. Device Info
class DeviceInfoPage extends StatefulWidget {
  const DeviceInfoPage({super.key, required this.deviceInfoService});

  final DeviceInfoService deviceInfoService;

  @override
  State<DeviceInfoPage> createState() => _DeviceInfoPageState();
}

class _DeviceInfoPageState extends State<DeviceInfoPage> {
  late Future<Map<String, String>> _infoFuture;

  @override
  void initState() {
    super.initState();
    _infoFuture = widget.deviceInfoService.getDetailedDeviceInfo();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Device Info')),
      body: FutureBuilder<Map<String, String>>(
        future: _infoFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState(label: 'Reading device metadata...');
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: 'Could not read device info.',
              onRetry: () => setState(
                () => _infoFuture = widget.deviceInfoService.getDetailedDeviceInfo(),
              ),
            );
          }
          final entries = (snapshot.data ?? {}).entries.toList();
          return ListView.separated(
            padding: const EdgeInsets.all(20),
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: extra.cardBorder, width: 1.2),
                ),
                child: Row(
                  children: [
                    Text(
                      entry.key,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: extra.muted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        entry.value,
                        textAlign: TextAlign.end,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// 6b. Network Status
class NetworkStatusPage extends StatefulWidget {
  const NetworkStatusPage({super.key, required this.connectivityService});

  final ConnectivityService connectivityService;

  @override
  State<NetworkStatusPage> createState() => _NetworkStatusPageState();
}

class _NetworkStatusPageState extends State<NetworkStatusPage> {
  StreamSubscription<NetworkKind>? _sub;
  NetworkKind _kind = NetworkKind.offline;
  DateTime _lastChanged = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    final current = await widget.connectivityService.checkNow();
    if (!mounted) return;
    setState(() {
      _kind = current;
      _lastChanged = DateTime.now();
    });
    _sub = widget.connectivityService.onNetworkChanged.listen((next) {
      if (!mounted) return;
      setState(() {
        _kind = next;
        _lastChanged = DateTime.now();
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    final icon = switch (_kind) {
      NetworkKind.wifi => Icons.wifi_rounded,
      NetworkKind.mobile => Icons.signal_cellular_alt_rounded,
      NetworkKind.offline => Icons.wifi_off_rounded,
    };

    final label = switch (_kind) {
      NetworkKind.wifi => 'Online • Wi-Fi',
      NetworkKind.mobile => 'Online • Mobile Data',
      NetworkKind.offline => 'Offline',
    };

    final accent = _kind == NetworkKind.offline
        ? colorScheme.error
        : colorScheme.tertiary;

    return Scaffold(
      appBar: AppBar(title: const Text('Network Status')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: extra.cardBorder, width: 1.2),
              boxShadow: AppTheme.cardShadows(context),
            ),
            child: Column(
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 44, color: accent),
                ),
                const SizedBox(height: 18),
                Text(label, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  'Last changed: ${Formatters.formatFullLocalDateTime(_lastChanged)}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: extra.softSurface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 20, color: extra.muted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Note: Wi-Fi is prioritized when both Wi-Fi and cellular are active. Mobile network generation (e.g. 4G vs 5G) cannot be detected by connectivity_plus.',
                    style: theme.textTheme.bodySmall,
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

// 6c. Sensor Test
class SensorTestPage extends StatefulWidget {
  const SensorTestPage({super.key});

  @override
  State<SensorTestPage> createState() => _SensorTestPageState();
}

class _SensorTestPageState extends State<SensorTestPage> {
  StreamSubscription<AccelerometerEvent>? _sub;
  double _x = 0;
  double _y = 0;
  double _z = 9.8;
  String? _error;

  @override
  void initState() {
    super.initState();
    try {
      _sub = accelerometerEventStream().listen(
        (event) {
          if (!mounted) return;
          setState(() {
            _x = event.x;
            _y = event.y;
            _z = event.z;
            _error = null;
          });
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => _error = 'Accelerometer sensor is unavailable on this device.');
        },
      );
    } catch (_) {
      _error = 'Accelerometer sensor could not be started.';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);
    final magnitude = GeoUtils.vectorMagnitude(_x, _y, _z);
    final moving = GeoUtils.isDeviceMoving(magnitude);
    final progress = (magnitude / 20.0).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(title: const Text('Sensor Test')),
      body: _error != null
          ? ErrorState(
              title: 'Sensor Unavailable',
              message: _error!,
              onRetry: () => setState(() => _error = null),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (moving) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            color: colorScheme.error),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Device is moving (${magnitude.toStringAsFixed(2)} m/s² > 12 m/s²)',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    _AxisCard(axis: 'X', value: _x),
                    const SizedBox(width: 10),
                    _AxisCard(axis: 'Y', value: _y),
                    const SizedBox(width: 10),
                    _AxisCard(axis: 'Z', value: _z),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: extra.cardBorder, width: 1.2),
                    boxShadow: AppTheme.cardShadows(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Magnitude', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Text(
                        '${magnitude.toStringAsFixed(2)} m/s²',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: moving ? colorScheme.error : colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          color: moving ? colorScheme.error : colorScheme.tertiary,
                          backgroundColor: extra.softSurface,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scale: 0 to 20 m/s² • Earth gravity ≈ 9.8 m/s²',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _AxisCard extends StatelessWidget {
  const _AxisCard({required this.axis, required this.value});

  final String axis;
  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final extra = AppTheme.extraOf(context);

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: extra.cardBorder, width: 1.2),
          boxShadow: AppTheme.cardShadows(context),
        ),
        child: Column(
          children: [
            Text(
              'Axis $axis',
              style: theme.textTheme.labelMedium?.copyWith(color: extra.muted),
            ),
            const SizedBox(height: 6),
            Text(
              value.toStringAsFixed(2),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 2),
            Text('m/s²', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
