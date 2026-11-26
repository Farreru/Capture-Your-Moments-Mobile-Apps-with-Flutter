class Validators {
  Validators._();

  static String? validateCaption(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length < 3) {
      return 'Caption must be at least 3 characters';
    }
    if (trimmed.length > 280) {
      return 'Caption must be 280 characters or fewer';
    }
    return null;
  }

  static String? validateUsername(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.length < 3) {
      return 'Username must be at least 3 characters';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final raw = value ?? '';
    if (raw.length < 6) {
      return 'Password must be at least 6 characters';
    }
    return null;
  }

  static String? validateHttpsUrl(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Server URL is required';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
      return 'Enter a valid HTTPS URL (e.g. https://api-capture.dev-bisa.my.id)';
    }
    return null;
  }

  /// Masks a secret leaving only the last 4 characters visible ("••••a9f2").
  static String maskSecret(String? value) {
    if (value == null || value.isEmpty) return '';
    if (value.length <= 4) return '••••';
    final tail = value.substring(value.length - 4);
    return '••••$tail';
  }
}
