import '../../services/api_service.dart';
import '../../services/secure_storage_service.dart';
import 'moment_repository.dart';

class AuthRepository {
  AuthRepository({
    required ApiService apiService,
    required SecureStorageService storageService,
    required MomentRepository momentRepository,
  })  : _apiService = apiService,
        _storageService = storageService,
        _momentRepository = momentRepository;

  final ApiService _apiService;
  final SecureStorageService _storageService;
  final MomentRepository _momentRepository;

  Future<({String? token, String? username})> loadSession() async {
    final token = await _storageService.readToken();
    final username = await _storageService.readUsername();
    return (token: token, username: username);
  }

  Future<AuthResult> login({
    required String username,
    required String password,
  }) async {
    final result = await _apiService.login(
      username: username,
      password: password,
    );
    await _storageService.writeToken(result.token);
    await _storageService.writeUsername(result.username);
    return result;
  }

  /// Register does not return a token, so we immediately call login.
  Future<AuthResult> registerAndLogin({
    required String username,
    required String password,
  }) async {
    await _apiService.register(username: username, password: password);
    return login(username: username, password: password);
  }

  Future<void> logout({bool clearLocalMoments = true}) async {
    await _storageService.clearAuth();
    if (clearLocalMoments) {
      await _momentRepository.clearAll();
    }
  }
}
