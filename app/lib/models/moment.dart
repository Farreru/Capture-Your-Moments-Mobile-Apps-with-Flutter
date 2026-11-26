class Moment {
  const Moment({
    this.localId,
    this.serverId,
    required this.caption,
    required this.mood,
    this.color,
    this.photoPath,
    this.photoUrl,
    this.latitude,
    this.longitude,
    this.address,
    this.deviceInfo,
    this.isPublic = false,
    this.isSynced = false,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
    this.username,
  });

  factory Moment.baru({
    required String caption,
    required String mood,
    String? color,
    String? photoPath,
    double? latitude,
    double? longitude,
    String? address,
    String? deviceInfo,
    bool isPublic = false,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return Moment(
      caption: caption.trim(),
      mood: mood,
      color: color,
      photoPath: photoPath,
      latitude: latitude,
      longitude: longitude,
      address: address,
      deviceInfo: deviceInfo,
      isPublic: isPublic,
      isSynced: false,
      isDeleted: false,
      createdAt: timestamp,
      updatedAt: timestamp,
    );
  }

  final int? localId;
  final int? serverId;
  final String caption;
  final String mood;
  final String? color;
  final String? photoPath;
  final String? photoUrl;
  final double? latitude;
  final double? longitude;
  final String? address;
  final String? deviceInfo;
  final bool isPublic;
  final bool isSynced;
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? username;

  bool get hasPhoto =>
      (photoPath != null && photoPath!.isNotEmpty) ||
      (photoUrl != null && photoUrl!.isNotEmpty);

  bool get hasLocation => latitude != null && longitude != null;

  Moment copyWith({
    int? localId,
    int? serverId,
    String? caption,
    String? mood,
    String? color,
    String? photoPath,
    String? photoUrl,
    double? latitude,
    double? longitude,
    String? address,
    String? deviceInfo,
    bool? isPublic,
    bool? isSynced,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? username,
  }) {
    return Moment(
      localId: localId ?? this.localId,
      serverId: serverId ?? this.serverId,
      caption: caption ?? this.caption,
      mood: mood ?? this.mood,
      color: color ?? this.color,
      photoPath: photoPath ?? this.photoPath,
      photoUrl: photoUrl ?? this.photoUrl,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      deviceInfo: deviceInfo ?? this.deviceInfo,
      isPublic: isPublic ?? this.isPublic,
      isSynced: isSynced ?? this.isSynced,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      username: username ?? this.username,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (localId != null) 'local_id': localId,
      'server_id': serverId,
      'caption': caption,
      'mood': mood,
      'color': color,
      'photo_path': photoPath,
      'photo_url': photoUrl,
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'device_info': deviceInfo,
      'is_public': isPublic ? 1 : 0,
      'is_synced': isSynced ? 1 : 0,
      'is_deleted': isDeleted ? 1 : 0,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory Moment.fromMap(Map<String, Object?> map) {
    return Moment(
      localId: map['local_id'] as int?,
      serverId: map['server_id'] as int?,
      caption: (map['caption'] as String?) ?? '',
      mood: (map['mood'] as String?) ?? 'nostalgic',
      color: map['color'] as String?,
      photoPath: map['photo_path'] as String?,
      photoUrl: map['photo_url'] as String?,
      latitude: _toDouble(map['latitude']),
      longitude: _toDouble(map['longitude']),
      address: map['address'] as String?,
      deviceInfo: map['device_info'] as String?,
      isPublic: _toBool(map['is_public']),
      isSynced: _toBool(map['is_synced']),
      isDeleted: _toBool(map['is_deleted']),
      createdAt: _parseDate(map['created_at'] as String?),
      updatedAt: _parseDate(map['updated_at'] as String?),
    );
  }

  factory Moment.fromJson(Map<String, dynamic> json) {
    return Moment(
      serverId: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}'),
      caption: (json['caption'] as String?) ?? '',
      mood: (json['mood'] as String?) ?? 'nostalgic',
      color: json['color'] as String?,
      photoUrl: json['photo_url'] as String?,
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      address: json['address'] as String?,
      deviceInfo: json['device_info'] as String?,
      isPublic: _toBool(json['is_public']),
      isSynced: true,
      isDeleted: false,
      createdAt: _parseDate(json['created_at'] as String?),
      updatedAt: _parseDate(json['updated_at'] as String?),
      username: json['username'] as String?,
    );
  }

  static double? _toDouble(Object? value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static bool _toBool(Object? value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    if (value is String) {
      final lower = value.toLowerCase();
      return lower == 'true' || lower == '1';
    }
    return false;
  }

  static DateTime _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return DateTime.now().toUtc();
    return DateTime.tryParse(raw)?.toUtc() ?? DateTime.now().toUtc();
  }
}
