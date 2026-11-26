class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

class NetworkException extends AppException {
  const NetworkException([
    super.message = 'Could not connect. Check your internet connection.',
  ]);
}

class AuthException extends AppException {
  const AuthException([
    super.message = 'Session expired. Please sign in again.',
  ]);
}

class ApiException extends AppException {
  const ApiException(super.message, {this.statusCode});
  final int? statusCode;
}

class LocationException extends AppException {
  const LocationException(
    super.message, {
    this.isPermissionDeniedForever = false,
    this.isServiceDisabled = false,
  });

  final bool isPermissionDeniedForever;
  final bool isServiceDisabled;
}
