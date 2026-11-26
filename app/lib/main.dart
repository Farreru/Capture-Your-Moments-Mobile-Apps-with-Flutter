import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'controllers/app_state_controllers.dart';
import 'controllers/auth_controller.dart';
import 'controllers/moments_controller.dart';
import 'data/app_database.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/moment_repository.dart';
import 'router/app_router.dart';
import 'services/api_service.dart';
import 'services/connectivity_service.dart';
import 'services/device_info_service.dart';
import 'services/location_service.dart';
import 'services/secure_storage_service.dart';
import 'services/sync_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CaptureYourMomentApp());
}

class CaptureYourMomentApp extends StatefulWidget {
  const CaptureYourMomentApp({super.key});

  @override
  State<CaptureYourMomentApp> createState() => _CaptureYourMomentAppState();
}

class _CaptureYourMomentAppState extends State<CaptureYourMomentApp> {
  late final SecureStorageService _storageService;
  late final ConnectivityService _connectivityService;
  late final LocationService _locationService;
  late final DeviceInfoService _deviceInfoService;
  late final MomentRepository _momentRepository;
  late final ApiService _apiService;
  late final AuthRepository _authRepository;
  late final SyncService _syncService;

  late final AuthController _authController;
  late final ThemeController _themeController;
  late final ConnectivityController _connectivityController;
  late final MomentsController _momentsController;
  late final ExploreController _exploreController;
  late final GoRouter _router;

  bool _bootstrapped = false;

  @override
  void initState() {
    super.initState();
    _storageService = SecureStorageService();
    _connectivityService = ConnectivityService();
    _locationService = LocationService();
    _deviceInfoService = DeviceInfoService();
    _momentRepository = MomentRepository(database: AppDatabase.instance);

    late AuthController authCtrl;
    _apiService = ApiService(
      baseUrlProvider: _storageService.readServerUrl,
      tokenProvider: _storageService.readToken,
      onUnauthorized: () => authCtrl.handleUnauthorized(),
    );

    _authRepository = AuthRepository(
      apiService: _apiService,
      storageService: _storageService,
      momentRepository: _momentRepository,
    );

    authCtrl = AuthController(authRepository: _authRepository);
    _authController = authCtrl;

    _syncService = SyncService(
      repository: _momentRepository,
      apiService: _apiService,
      connectivityService: _connectivityService,
    );

    _themeController = ThemeController(storageService: _storageService);
    _momentsController = MomentsController(
      repository: _momentRepository,
      syncService: _syncService,
      locationService: _locationService,
    );
    _exploreController = ExploreController(apiService: _apiService);
    _connectivityController = ConnectivityController(
      connectivityService: _connectivityService,
      onReconnected: () {
        if (_authController.isAuthenticated) {
          _momentsController.syncNow();
        }
      },
    );

    _router = AppRouter.create(
      authController: _authController,
      momentsController: _momentsController,
      exploreController: _exploreController,
      connectivityController: _connectivityController,
      themeController: _themeController,
      locationService: _locationService,
      deviceInfoService: _deviceInfoService,
      connectivityService: _connectivityService,
      storageService: _storageService,
      apiService: _apiService,
      onPostLogin: _onAuthenticatedStart,
    );

    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await Future.wait([
      _themeController.initialize(),
      _authController.initialize(),
      _connectivityController.initialize(),
    ]);
    if (!mounted) return;
    setState(() => _bootstrapped = true);

    if (_authController.isAuthenticated) {
      await _onAuthenticatedStart();
    }
  }

  Future<void> _onAuthenticatedStart() async {
    await _momentsController.loadLocal();
    _momentsController.refreshCurrentLocation();
    _momentsController.syncNow();
  }

  @override
  void dispose() {
    _router.dispose();
    _authController.dispose();
    _themeController.dispose();
    _connectivityController.dispose();
    _momentsController.dispose();
    _exploreController.dispose();
    _apiService.dispose();
    _locationService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_bootstrapped) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        home: const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return ListenableBuilder(
      listenable: _themeController,
      builder: (context, _) {
        return MaterialApp.router(
          title: 'Capture Your Moment',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: _themeController.themeMode,
          routerConfig: _router,
        );
      },
    );
  }
}
