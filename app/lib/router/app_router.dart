import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../controllers/app_state_controllers.dart';
import '../controllers/auth_controller.dart';
import '../controllers/moments_controller.dart';
import '../models/moment.dart';
import '../pages/diagnostics_pages.dart';
import '../pages/explore_page.dart';
import '../pages/home_page.dart';
import '../pages/login_page.dart';
import '../pages/moment_detail_page.dart';
import '../pages/moment_map_page.dart';
import '../pages/new_moment_page.dart';
import '../pages/private_vault_page.dart';
import '../pages/profile_page.dart';
import '../services/api_service.dart';
import '../services/connectivity_service.dart';
import '../services/device_info_service.dart';
import '../services/location_service.dart';
import '../services/secure_storage_service.dart';
import '../widgets/app_shell.dart';

class AppRouter {
  static GoRouter create({
    required AuthController authController,
    required MomentsController momentsController,
    required ExploreController exploreController,
    required ConnectivityController connectivityController,
    required ThemeController themeController,
    required LocationService locationService,
    required DeviceInfoService deviceInfoService,
    required ConnectivityService connectivityService,
    required SecureStorageService storageService,
    required ApiService apiService,
    VoidCallback? onPostLogin,
  }) {
    return GoRouter(
      initialLocation: '/',
      refreshListenable: authController,
      redirect: (context, state) {
        final loggedIn = authController.isAuthenticated;
        final goingToLogin = state.matchedLocation == '/login';

        if (!loggedIn && !goingToLogin) return '/login';
        if (loggedIn && goingToLogin) return '/';
        return null;
      },
      routes: [
        GoRoute(
          path: '/login',
          builder: (context, state) => LoginPage(
            authController: authController,
            onAuthenticated: onPostLogin,
          ),
        ),
        ShellRoute(
          builder: (context, state, child) => AppShell(
            location: state.uri.path,
            onCaptureTap: () => context.push('/new'),
            child: child,
          ),
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => HomePage(
                momentsController: momentsController,
                connectivityController: connectivityController,
                authController: authController,
              ),
            ),
            GoRoute(
              path: '/map',
              builder: (context, state) {
                final lat = double.tryParse(state.uri.queryParameters['lat'] ?? '');
                final lng = double.tryParse(state.uri.queryParameters['lng'] ?? '');
                final focus = (lat != null && lng != null) ? LatLng(lat, lng) : null;
                return MomentMapPage(
                  momentsController: momentsController,
                  connectivityController: connectivityController,
                  authController: authController,
                  locationService: locationService,
                  initialFocus: focus,
                );
              },
            ),
            GoRoute(
              path: '/explore',
              builder: (context, state) => ExplorePage(
                exploreController: exploreController,
                connectivityController: connectivityController,
                authController: authController,
              ),
            ),
            GoRoute(
              path: '/profile',
              builder: (context, state) => ProfilePage(
                authController: authController,
                momentsController: momentsController,
                connectivityController: connectivityController,
                themeController: themeController,
              ),
            ),
          ],
        ),
        GoRoute(
          path: '/new',
          builder: (context, state) => NewMomentPage(
            momentsController: momentsController,
            connectivityController: connectivityController,
            locationService: locationService,
            deviceInfoService: deviceInfoService,
          ),
        ),
        GoRoute(
          path: '/detail/:id',
          builder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '');
            final extraMoment = state.extra is Moment ? state.extra as Moment : null;
            final moment = extraMoment ??
                (id != null ? momentsController.findByLocalId(id) : null);
            if (moment == null) {
              return const Scaffold(
                body: Center(child: Text('Moment not found')),
              );
            }
            return MomentDetailPage(
              initialMoment: moment,
              momentsController: momentsController,
              readOnly: false,
            );
          },
        ),
        GoRoute(
          path: '/explore/detail',
          builder: (context, state) {
            final moment = state.extra is Moment ? state.extra as Moment : null;
            if (moment == null) {
              return const Scaffold(
                body: Center(child: Text('Moment not found')),
              );
            }
            return MomentDetailPage(
              initialMoment: moment,
              momentsController: momentsController,
              readOnly: true,
            );
          },
        ),
        GoRoute(
          path: '/diagnostics/device',
          builder: (context, state) => DeviceInfoPage(
            deviceInfoService: deviceInfoService,
          ),
        ),
        GoRoute(
          path: '/diagnostics/network',
          builder: (context, state) => NetworkStatusPage(
            connectivityService: connectivityService,
          ),
        ),
        GoRoute(
          path: '/diagnostics/sensor',
          builder: (context, state) => const SensorTestPage(),
        ),
        GoRoute(
          path: '/vault',
          builder: (context, state) => PrivateVaultPage(
            storageService: storageService,
            apiService: apiService,
          ),
        ),
      ],
    );
  }
}
