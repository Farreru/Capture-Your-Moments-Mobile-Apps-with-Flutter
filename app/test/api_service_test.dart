import 'dart:async';
import 'dart:convert';

import 'package:capture_your_moment/services/api_service.dart';
import 'package:capture_your_moment/services/exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('ApiService', () {
    test('login succeeds and returns token and username', () async {
      final client = MockClient((request) async {
        expect(request.url.toString(), 'https://api-capture.dev-bisa.my.id/auth/login');
        expect(request.headers['Accept'], 'application/json');
        return http.Response(
          jsonEncode({'token': 'tok_12345', 'username': 'maya'}),
          200,
        );
      });

      final api = ApiService(client: client);
      final result = await api.login(username: 'maya', password: 'password123');
      expect(result.token, 'tok_12345');
      expect(result.username, 'maya');
    });

    test('maps {"error": ...} non-2xx responses to ApiException', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({'error': 'Username sudah digunakan'}),
          400,
        );
      });

      final api = ApiService(client: client);
      expect(
        () => api.register(username: 'maya', password: 'password123'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Username sudah digunakan')
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    });

    test('401 on protected endpoint throws AuthException and calls onUnauthorized', () async {
      var unauthorizedCalled = false;
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer expired_tok');
        return http.Response(
          jsonEncode({'error': 'Token tidak valid atau sudah kedaluwarsa'}),
          401,
        );
      });

      final api = ApiService(
        client: client,
        tokenProvider: () async => 'expired_tok',
        onUnauthorized: () async {
          unauthorizedCalled = true;
        },
      );

      await expectLater(
        () => api.fetchMyMoments(),
        throwsA(isA<AuthException>()),
      );
      expect(unauthorizedCalled, isTrue);
    });

    test('refuses non-HTTPS URLs without sending any HTTP request', () async {
      var requestSent = false;
      final client = MockClient((request) async {
        requestSent = true;
        return http.Response('{}', 200);
      });

      final api = ApiService(
        client: client,
        baseUrlProvider: () async => 'http://insecure.example.com',
      );

      await expectLater(
        () => api.checkHealth(),
        throwsA(isA<ApiException>()),
      );
      expect(requestSent, isFalse);
    });

    test('maps TimeoutException to NetworkException', () async {
      final client = MockClient((request) async {
        throw TimeoutException('timed out');
      });

      final api = ApiService(client: client);
      await expectLater(
        () => api.checkHealth(),
        throwsA(isA<NetworkException>()),
      );
    });
  });
}
