import 'package:flutter/foundation.dart';

import '../data/repositories/auth_repository.dart';
import '../services/exceptions.dart';

class AuthController extends ChangeNotifier {
  AuthController({required AuthRepository authRepository})
      : _authRepository = authRepository;

  final AuthRepository _authRepository;

  String? _token;
  String? _username;
  bool _initialized = false;
  bool _isLoading = false;
  String? _errorMessage;

  String? get token => _token;
  String? get username => _username;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get isInitialized => _initialized;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> initialize() async {
    final session = await _authRepository.loadSession();
    _token = session.token;
    _username = session.username;
    _initialized = true;
    notifyListeners();
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await _authRepository.login(
        username: username,
        password: password,
      );
      _token = result.token;
      _username = result.username;
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unexpected error while signing in.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> register({
    required String username,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await _authRepository.registerAndLogin(
        username: username,
        password: password,
      );
      _token = result.token;
      _username = result.username;
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unexpected error while creating account.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _authRepository.logout(clearLocalMoments: true);
    _token = null;
    _username = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> handleUnauthorized() async {
    await _authRepository.logout(clearLocalMoments: false);
    _token = null;
    _username = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
