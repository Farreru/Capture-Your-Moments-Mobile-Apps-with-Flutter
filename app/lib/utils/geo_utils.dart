import 'dart:math' as math;

class GeoUtils {
  GeoUtils._();

  static const double _earthRadiusKm = 6371.0;

  /// Returns Haversine great-circle distance in kilometers.
  static double haversineDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return _earthRadiusKm * c;
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  static String formatDistance(double km) {
    return '${km.toStringAsFixed(1)} km away';
  }

  /// Stability metric from accelerometer magnitude (m/s^2).
  /// stability = 1 - (|magnitude - 9.8| / 5), clamped to [0, 1].
  static double calculateStability(double magnitude) {
    final raw = 1.0 - ((magnitude - 9.8).abs() / 5.0);
    return raw.clamp(0.0, 1.0);
  }

  /// Returns true when accelerometer magnitude indicates significant motion.
  static bool isDeviceMoving(double magnitude) => magnitude > 12.0;

  /// Accelerometer vector magnitude sqrt(x^2 + y^2 + z^2).
  static double vectorMagnitude(double x, double y, double z) {
    return math.sqrt(x * x + y * y + z * z);
  }
}
