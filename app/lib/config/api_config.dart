class ApiConfig {
  ApiConfig._();

  static const String defaultBaseUrl = 'https://api-capture.dev-bisa.my.id';
  static const Duration requestTimeout = Duration(seconds: 10);
  static const Duration uploadTimeout = Duration(seconds: 30);
  static const String nominatimBaseUrl = 'https://nominatim.openstreetmap.org';
  static const String nominatimUserAgent =
      'CaptureYourMoment/1.0 (https://api-capture.dev-bisa.my.id)';
  static const String mapUserAgentPackageName =
      'id.my.devbisa.capture_your_moment';
}
