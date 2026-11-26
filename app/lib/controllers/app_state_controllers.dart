import 'dart:async';

import 'package:flutter/material.dart';

import '../services/connectivity_service.dart';
import '../services/secure_storage_service.dart';
import '../widgets/common_cards.dart';

class ThemeController extends ChangeNotifier {
  ThemeController({required SecureStorageService storageService})
      : _storageService = storageService;

  final SecureStorageService _storageService;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  bool isDarkEffective(BuildContext context) {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  Future<void> initialize() async {
    final stored = await _storageService.readThemeMode();
    _themeMode = switch (stored) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
    notifyListeners();
  }

  Future<void> setDarkMode(bool enabled) async {
    _themeMode = enabled ? ThemeMode.dark : ThemeMode.light;
    await _storageService.writeThemeMode(enabled ? 'dark' : 'light');
    notifyListeners();
  }
}

class ConnectivityController extends ChangeNotifier {
  ConnectivityController({
    required ConnectivityService connectivityService,
    VoidCallback? onReconnected,
  })  : _connectivityService = connectivityService,
        _onReconnected = onReconnected;

  final ConnectivityService _connectivityService;
  final VoidCallback? _onReconnected;

  StreamSubscription<NetworkKind>? _subscription;
  NetworkKind _networkKind = NetworkKind.wifi;
  DateTime _lastChangedAt = DateTime.now();

  NetworkKind get networkKind => _networkKind;
  bool get isOnline => _networkKind != NetworkKind.offline;
  DateTime get lastChangedAt => _lastChangedAt;

  Future<void> initialize() async {
    _networkKind = await _connectivityService.checkNow();
    _lastChangedAt = DateTime.now();
    notifyListeners();

    _subscription = _connectivityService.onNetworkChanged.listen((kind) {
      final wasOffline = _networkKind == NetworkKind.offline;
      if (kind != _networkKind) {
        _networkKind = kind;
        _lastChangedAt = DateTime.now();
        notifyListeners();
        if (wasOffline && kind != NetworkKind.offline) {
          _onReconnected?.call();
        }
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
