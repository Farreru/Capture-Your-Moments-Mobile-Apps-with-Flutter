import 'package:capture_your_moment/controllers/app_state_controllers.dart';
import 'package:capture_your_moment/controllers/auth_controller.dart';
import 'package:capture_your_moment/controllers/moments_controller.dart';
import 'package:capture_your_moment/data/app_database.dart';
import 'package:capture_your_moment/data/repositories/auth_repository.dart';
import 'package:capture_your_moment/data/repositories/moment_repository.dart';
import 'package:capture_your_moment/pages/home_page.dart';
import 'package:capture_your_moment/pages/login_page.dart';
import 'package:capture_your_moment/services/api_service.dart';
import 'package:capture_your_moment/services/connectivity_service.dart';
import 'package:capture_your_moment/services/location_service.dart';
import 'package:capture_your_moment/services/secure_storage_service.dart';
import 'package:capture_your_moment/services/sync_service.dart';
import 'package:capture_your_moment/widgets/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _data = {};

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('Login form displays validation errors for short inputs', (tester) async {
    final db = AppDatabase.forTesting(path: inMemoryDatabasePath);
    final repo = MomentRepository(database: db);
    final storage = SecureStorageService(store: _InMemoryKeyValueStore());
    final api = ApiService(client: MockClient((_) async => http.Response('{}', 200)));
    final authRepo = AuthRepository(
      apiService: api,
      storageService: storage,
      momentRepository: repo,
    );
    final authController = AuthController(authRepository: authRepo);

    await tester.pumpWidget(
      MaterialApp(
        home: LoginPage(authController: authController),
      ),
    );

    await tester.enterText(find.byType(TextFormField).first, 'ab');
    await tester.enterText(find.byType(TextFormField).last, '123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();

    expect(find.text('Username must be at least 3 characters'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    authController.dispose();
    await db.close();
  });

  testWidgets('AppShell renders all 4 bottom nav items and Capture FAB', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(
          location: '/',
          onCaptureTap: () {},
          child: const Center(child: Text('Body')),
        ),
      ),
    );

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('HomePage shows empty state when there are zero moments', (tester) async {
    final db = AppDatabase.forTesting(path: inMemoryDatabasePath);
    final repo = MomentRepository(database: db);
    final storage = SecureStorageService(store: _InMemoryKeyValueStore());
    final api = ApiService(client: MockClient((_) async => http.Response('[]', 200)));
    final connService = ConnectivityService();
    final syncService = SyncService(
      repository: repo,
      apiService: api,
      connectivityService: connService,
    );
    final momentsController = MomentsController(
      repository: repo,
      syncService: syncService,
      locationService: LocationService(),
    );
    final connectivityController = ConnectivityController(
      connectivityService: connService,
    );
    final authController = AuthController(
      authRepository: AuthRepository(
        apiService: api,
        storageService: storage,
        momentRepository: repo,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: HomePage(
          momentsController: momentsController,
          connectivityController: connectivityController,
          authController: authController,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No moments yet — capture your first one'), findsOneWidget);
    expect(find.text('Capture First Moment'), findsOneWidget);

    momentsController.dispose();
    connectivityController.dispose();
    authController.dispose();
    await db.close();
  });
}
