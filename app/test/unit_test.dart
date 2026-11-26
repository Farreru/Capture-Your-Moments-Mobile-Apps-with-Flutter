import 'package:capture_your_moment/models/moment.dart';
import 'package:capture_your_moment/models/mood.dart';
import 'package:capture_your_moment/utils/geo_utils.dart';
import 'package:capture_your_moment/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GeoUtils', () {
    test('haversineDistanceKm computes Jakarta to Bandung accurately', () {
      // Monas Jakarta (-6.1754, 106.8272) to Gedung Sate Bandung (-6.9025, 107.6188)
      final km = GeoUtils.haversineDistanceKm(
        -6.1754,
        106.8272,
        -6.9025,
        107.6188,
      );
      expect(km, closeTo(119.1, 2.0));
    });

    test('haversineDistanceKm returns 0 for identical coordinates', () {
      expect(GeoUtils.haversineDistanceKm(37.7749, -122.4194, 37.7749, -122.4194),
          closeTo(0.0, 0.0001));
    });

    test('calculateStability clamps between 0 and 1 around 9.8 m/s^2', () {
      expect(GeoUtils.calculateStability(9.8), closeTo(1.0, 0.0001));
      expect(GeoUtils.calculateStability(12.3), closeTo(0.5, 0.0001));
      expect(GeoUtils.calculateStability(25.0), equals(0.0));
      expect(GeoUtils.calculateStability(0.0), equals(0.0));
      expect(GeoUtils.isDeviceMoving(12.1), isTrue);
      expect(GeoUtils.isDeviceMoving(9.8), isFalse);
    });
  });

  group('Validators', () {
    test('caption validator enforces min 3 and max 280 characters', () {
      expect(Validators.validateCaption(''), 'Caption must be at least 3 characters');
      expect(Validators.validateCaption('Hi'), 'Caption must be at least 3 characters');
      expect(Validators.validateCaption('Hey'), isNull);
      expect(Validators.validateCaption('a' * 281), isNotNull);
    });

    test('username and password validators enforce lengths', () {
      expect(Validators.validateUsername('ab'), isNotNull);
      expect(Validators.validateUsername('abc'), isNull);
      expect(Validators.validatePassword('12345'), isNotNull);
      expect(Validators.validatePassword('123456'), isNull);
    });

    test('HTTPS URL validator rejects http and invalid URLs', () {
      expect(Validators.validateHttpsUrl('http://example.com'), isNotNull);
      expect(Validators.validateHttpsUrl('not-a-url'), isNotNull);
      expect(
        Validators.validateHttpsUrl('https://api-capture.dev-bisa.my.id'),
        isNull,
      );
    });

    test('maskSecret keeps only last 4 characters', () {
      expect(Validators.maskSecret('secret_token_a9f2'), '••••a9f2');
      expect(Validators.maskSecret('1234'), '••••');
      expect(Validators.maskSecret(''), '');
    });
  });

  group('MoodCatalog', () {
    test('contains exactly 6 canonical moods', () {
      expect(MoodCatalog.all.length, 6);
      expect(
        MoodCatalog.all.map((m) => m.key).toList(),
        ['nostalgic', 'cozy', 'calm', 'energized', 'adventurous', 'reflective'],
      );
      expect(MoodCatalog.displayFor('cozy'), '☕ Cozy');
      expect(MoodCatalog.displayFor('reflective'), '🌙 Reflective');
    });
  });

  group('Moment model', () {
    test('toMap and fromMap round-trip SQLite types cleanly', () {
      final created = Moment.baru(
        caption: 'Golden hour coffee',
        mood: 'cozy',
        color: '#2EC4B6',
        latitude: -6.2088,
        longitude: 106.8456,
        address: 'Jakarta',
        deviceInfo: 'Pixel 7 • Android 14',
        isPublic: true,
      ).copyWith(localId: 7, serverId: 42, isSynced: true);

      final map = created.toMap();
      expect(map['is_public'], 1);
      expect(map['is_synced'], 1);
      expect(map['is_deleted'], 0);

      final restored = Moment.fromMap(map);
      expect(restored.localId, 7);
      expect(restored.serverId, 42);
      expect(restored.caption, 'Golden hour coffee');
      expect(restored.mood, 'cozy');
      expect(restored.latitude, closeTo(-6.2088, 0.00001));
      expect(restored.isPublic, isTrue);
      expect(restored.isSynced, isTrue);
      expect(restored.isDeleted, isFalse);
    });

    test('fromJson parses backend payload accurately', () {
      final json = <String, dynamic>{
        'id': 99,
        'user_id': 3,
        'caption': 'Sunset walk',
        'mood': 'nostalgic',
        'color': null,
        'photo_url': 'https://api-capture.dev-bisa.my.id/uploads/abc.jpg',
        'latitude': 37.7749,
        'longitude': -122.4194,
        'address': 'San Francisco',
        'device_info': 'iPhone 15 • iOS 17',
        'is_public': true,
        'created_at': '2026-11-26T10:00:00Z',
        'updated_at': '2026-11-26T10:05:00Z',
        'username': 'elena',
      };

      final moment = Moment.fromJson(json);
      expect(moment.serverId, 99);
      expect(moment.photoUrl, 'https://api-capture.dev-bisa.my.id/uploads/abc.jpg');
      expect(moment.isPublic, isTrue);
      expect(moment.isSynced, isTrue);
      expect(moment.username, 'elena');
    });
  });
}
