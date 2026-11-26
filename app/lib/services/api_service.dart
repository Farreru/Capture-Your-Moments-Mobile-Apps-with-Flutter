import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;

import '../config/api_config.dart';
import '../models/moment.dart';
import 'exceptions.dart';

class AuthResult {
  const AuthResult({required this.token, required this.username});
  final String token;
  final String username;
}

class HealthResult {
  const HealthResult({required this.status, required this.elapsedMs});
  final String status;
  final int elapsedMs;
}

class ApiService {
  ApiService({
    http.Client? client,
    Future<String> Function()? baseUrlProvider,
    Future<String?> Function()? tokenProvider,
    Future<void> Function()? onUnauthorized,
  })  : _client = client ?? http.Client(),
        _baseUrlProvider = baseUrlProvider ?? (() async => ApiConfig.defaultBaseUrl),
        _tokenProvider = tokenProvider ?? (() async => null),
        _onUnauthorized = onUnauthorized;

  final http.Client _client;
  final Future<String> Function() _baseUrlProvider;
  final Future<String?> Function() _tokenProvider;
  final Future<void> Function()? _onUnauthorized;

  Future<Uri> _buildUri(String path, [Map<String, String>? queryParameters]) async {
    final base = (await _baseUrlProvider()).trim().replaceAll(RegExp(r'/+$'), '');
    final baseUri = Uri.tryParse(base);
    if (baseUri == null ||
        baseUri.scheme.toLowerCase() != 'https' ||
        baseUri.host.isEmpty) {
      throw const ApiException('Only HTTPS server URLs are allowed.');
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final full = Uri.parse('$base$normalizedPath');
    return queryParameters == null
        ? full
        : full.replace(queryParameters: queryParameters);
  }

  Future<Map<String, String>> _headers({
    bool requiresAuth = false,
    bool optionalAuth = false,
    bool isJson = true,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (isJson) 'Content-Type': 'application/json',
    };
    if (requiresAuth || optionalAuth) {
      final token = await _tokenProvider();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      } else if (requiresAuth) {
        await _onUnauthorized?.call();
        throw const AuthException();
      }
    }
    return headers;
  }

  Future<HealthResult> checkHealth({String? overrideBaseUrl}) async {
    final sw = Stopwatch()..start();
    final uri = overrideBaseUrl != null
        ? _validateHttpsUri(overrideBaseUrl, '/health')
        : await _buildUri('/health');

    final response = await _guardRequest(
      () => _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(ApiConfig.requestTimeout),
    );
    sw.stop();

    final data = await _handleResponse(response, protected: false);
    final statusText = (data is Map && data['status'] != null)
        ? data['status'].toString()
        : 'ok';
    return HealthResult(status: statusText, elapsedMs: sw.elapsedMilliseconds);
  }

  Uri _validateHttpsUri(String baseUrl, String path) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final parsed = Uri.tryParse(base);
    if (parsed == null ||
        parsed.scheme.toLowerCase() != 'https' ||
        parsed.host.isEmpty) {
      throw const ApiException('Only HTTPS server URLs are allowed.');
    }
    return Uri.parse('$base$path');
  }

  Future<void> register({
    required String username,
    required String password,
  }) async {
    final uri = await _buildUri('/auth/register');
    final headers = await _headers();
    final response = await _guardRequest(
      () => _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode({'username': username.trim(), 'password': password}),
          )
          .timeout(ApiConfig.requestTimeout),
    );
    await _handleResponse(response, protected: false);
  }

  Future<AuthResult> login({
    required String username,
    required String password,
  }) async {
    final uri = await _buildUri('/auth/login');
    final headers = await _headers();
    final response = await _guardRequest(
      () => _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode({'username': username.trim(), 'password': password}),
          )
          .timeout(ApiConfig.requestTimeout),
    );
    final data = await _handleResponse(response, protected: false);
    if (data is! Map<String, dynamic> ||
        data['token'] == null ||
        data['username'] == null) {
      throw const ApiException('Invalid login response from server.');
    }
    return AuthResult(
      token: data['token'] as String,
      username: data['username'] as String,
    );
  }

  Future<List<Moment>> fetchMyMoments() async {
    final uri = await _buildUri('/moments');
    final headers = await _headers(requiresAuth: true, isJson: false);
    final response = await _guardRequest(
      () => _client.get(uri, headers: headers).timeout(ApiConfig.requestTimeout),
    );
    final data = await _handleResponse(response, protected: true);
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(Moment.fromJson)
        .toList();
  }

  Future<Moment> fetchMomentDetail(int serverId) async {
    final uri = await _buildUri('/moments/$serverId');
    final headers = await _headers(optionalAuth: true, isJson: false);
    final response = await _guardRequest(
      () => _client.get(uri, headers: headers).timeout(ApiConfig.requestTimeout),
    );
    final data = await _handleResponse(response, protected: false);
    return Moment.fromJson(data as Map<String, dynamic>);
  }

  Future<Moment> createMoment(Moment moment) async {
    final uri = await _buildUri('/moments');
    final headers = await _headers(requiresAuth: true, isJson: false);
    final request = http.MultipartRequest('POST', uri)..headers.addAll(headers);

    request.fields['caption'] = moment.caption;
    request.fields['mood'] = moment.mood;
    if (moment.color != null && moment.color!.isNotEmpty) {
      request.fields['color'] = moment.color!;
    }
    if (moment.latitude != null) {
      request.fields['latitude'] = moment.latitude.toString();
    }
    if (moment.longitude != null) {
      request.fields['longitude'] = moment.longitude.toString();
    }
    if (moment.address != null && moment.address!.isNotEmpty) {
      request.fields['address'] = moment.address!;
    }
    if (moment.deviceInfo != null && moment.deviceInfo!.isNotEmpty) {
      request.fields['device_info'] = moment.deviceInfo!;
    }
    request.fields['is_public'] = moment.isPublic ? 'true' : 'false';

    final hasFile = moment.photoPath != null &&
        moment.photoPath!.isNotEmpty &&
        File(moment.photoPath!).existsSync();

    if (hasFile) {
      final path = moment.photoPath!;
      final ext = p.extension(path).toLowerCase();
      final isPng = ext == '.png';
      final uploadName = isPng
          ? '${p.basenameWithoutExtension(path)}.png'
          : '${p.basenameWithoutExtension(path)}.jpg';
      request.files.add(
        await http.MultipartFile.fromPath(
          'photo',
          path,
          filename: uploadName,
          contentType: MediaType('image', isPng ? 'png' : 'jpeg'),
        ),
      );
    }

    final timeout = hasFile ? ApiConfig.uploadTimeout : ApiConfig.requestTimeout;
    final streamed = await _guardRequest(
      () => _client.send(request).timeout(timeout),
    );
    final response = await http.Response.fromStream(streamed);
    final data = await _handleResponse(response, protected: true);
    return Moment.fromJson(data as Map<String, dynamic>);
  }

  Future<Moment> updateMoment({
    required int serverId,
    String? caption,
    String? mood,
    bool? isPublic,
  }) async {
    final uri = await _buildUri('/moments/$serverId');
    final headers = await _headers(requiresAuth: true);
    final body = <String, dynamic>{
      if (caption != null) 'caption': caption.trim(),
      'mood': ?mood,
      'is_public': ?isPublic,
    };

    final response = await _guardRequest(
      () => _client
          .put(uri, headers: headers, body: jsonEncode(body))
          .timeout(ApiConfig.requestTimeout),
    );
    final data = await _handleResponse(response, protected: true);
    return Moment.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteMoment(int serverId) async {
    final uri = await _buildUri('/moments/$serverId');
    final headers = await _headers(requiresAuth: true, isJson: false);
    final response = await _guardRequest(
      () => _client
          .delete(uri, headers: headers)
          .timeout(ApiConfig.requestTimeout),
    );
    await _handleResponse(response, protected: true);
  }

  Future<List<Moment>> fetchExplore({int limit = 20, int offset = 0}) async {
    final clampedLimit = limit.clamp(1, 100);
    final uri = await _buildUri('/explore', {
      'limit': clampedLimit.toString(),
      'offset': offset.toString(),
    });
    final response = await _guardRequest(
      () => _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(ApiConfig.requestTimeout),
    );
    final data = await _handleResponse(response, protected: false);
    if (data is! List) return const [];
    return data
        .whereType<Map<String, dynamic>>()
        .map(Moment.fromJson)
        .toList();
  }

  Future<T> _guardRequest<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on TimeoutException {
      throw const NetworkException('Request timed out. Please try again.');
    } on SocketException {
      throw const NetworkException('Could not connect. Check your internet.');
    } on http.ClientException {
      throw const NetworkException('Network error. Check your internet.');
    }
  }

  Future<dynamic> _handleResponse(
    http.Response response, {
    required bool protected,
  }) async {
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        decoded = null;
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }

    final errorMessage = (decoded is Map && decoded['error'] != null)
        ? decoded['error'].toString()
        : 'Server error (${response.statusCode})';

    if (response.statusCode == 401) {
      if (protected) {
        await _onUnauthorized?.call();
        throw AuthException(errorMessage);
      }
      throw ApiException(errorMessage, statusCode: 401);
    }

    throw ApiException(errorMessage, statusCode: response.statusCode);
  }

  void dispose() {
    _client.close();
  }
}
