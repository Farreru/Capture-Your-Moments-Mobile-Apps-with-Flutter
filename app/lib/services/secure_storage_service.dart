import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/api_config.dart';

abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyValueStore implements KeyValueStore {
  FlutterSecureKeyValueStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class SecureStorageService {
  SecureStorageService({KeyValueStore? store})
      : _store = store ?? FlutterSecureKeyValueStore();

  final KeyValueStore _store;

  static const _tokenKey = 'auth_token';
  static const _usernameKey = 'auth_username';
  static const _vaultSecretKey = 'vault_secret_pin';
  static const _serverUrlKey = 'custom_server_url';
  static const _themeModeKey = 'theme_mode';

  Future<String?> readToken() => _store.read(_tokenKey);
  Future<void> writeToken(String token) => _store.write(_tokenKey, token);
  Future<void> deleteToken() => _store.delete(_tokenKey);

  Future<String?> readUsername() => _store.read(_usernameKey);
  Future<void> writeUsername(String username) =>
      _store.write(_usernameKey, username);
  Future<void> deleteUsername() => _store.delete(_usernameKey);

  Future<void> clearAuth() async {
    await deleteToken();
    await deleteUsername();
  }

  Future<String?> readVaultSecret() => _store.read(_vaultSecretKey);
  Future<void> writeVaultSecret(String secret) =>
      _store.write(_vaultSecretKey, secret);
  Future<void> deleteVaultSecret() => _store.delete(_vaultSecretKey);

  Future<String> readServerUrl() async {
    final stored = await _store.read(_serverUrlKey);
    if (stored == null || stored.trim().isEmpty) {
      return ApiConfig.defaultBaseUrl;
    }
    return stored.trim().replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> writeServerUrl(String url) =>
      _store.write(_serverUrlKey, url.trim().replaceAll(RegExp(r'/+$'), ''));

  Future<void> resetServerUrl() => _store.delete(_serverUrlKey);

  Future<String?> readThemeMode() => _store.read(_themeModeKey);
  Future<void> writeThemeMode(String mode) => _store.write(_themeModeKey, mode);
}
