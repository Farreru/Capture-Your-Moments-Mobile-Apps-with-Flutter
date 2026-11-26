import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'exceptions.dart';

class LocationSnapshot {
  const LocationSnapshot({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    this.address,
    this.city,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final String? address;
  final String? city;
  final DateTime timestamp;
}

class LocationService {
  LocationService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Position> getCurrentPosition() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationException(
        'Location services are disabled. Turn on GPS in device settings.',
        isServiceDisabled: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const LocationException(
          'Location permission was denied. Grant permission to stamp places.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'Location permission is permanently denied. Enable it in app settings.',
        isPermissionDeniedForever: true,
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Future<LocationSnapshot> getCurrentSnapshot() async {
    final pos = await getCurrentPosition();
    final geo = await reverseGeocode(pos.latitude, pos.longitude);
    return LocationSnapshot(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracyMeters: pos.accuracy,
      address: geo.address,
      city: geo.city,
      timestamp: DateTime.now(),
    );
  }

  Stream<Position> getPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    );
  }

  Future<({String? address, String? city})> reverseGeocode(
    double latitude,
    double longitude,
  ) async {
    try {
      final uri = Uri.parse('${ApiConfig.nominatimBaseUrl}/reverse').replace(
        queryParameters: {
          'format': 'jsonv2',
          'lat': latitude.toString(),
          'lon': longitude.toString(),
          'zoom': '16',
          'addressdetails': '1',
        },
      );
      final response = await _client.get(
        uri,
        headers: const {
          'User-Agent': ApiConfig.nominatimUserAgent,
          'Accept-Language': 'id',
          'Accept': 'application/json',
        },
      ).timeout(ApiConfig.requestTimeout);

      if (response.statusCode != 200) {
        return (address: null, city: null);
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final addr = json['address'] as Map<String, dynamic>?;
      final city = (addr?['city'] ??
              addr?['town'] ??
              addr?['village'] ??
              addr?['county'] ??
              addr?['state'])
          ?.toString();

      final parts = <String>[];
      for (final key in ['amenity', 'road', 'suburb', 'neighbourhood', 'city', 'town']) {
        final v = addr?[key]?.toString();
        if (v != null && v.isNotEmpty && !parts.contains(v)) {
          parts.add(v);
        }
        if (parts.length >= 3) break;
      }

      final formatted = parts.isNotEmpty
          ? parts.join(', ')
          : json['display_name']?.toString();
      return (address: formatted, city: city);
    } catch (_) {
      return (address: null, city: null);
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  void dispose() {
    _client.close();
  }
}
