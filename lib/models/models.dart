// lib/models/models.dart
import 'package:google_maps_flutter/google_maps_flutter.dart';

// User / Member

enum UserRole { tourist, guide }

class AppUser {
  final String id;
  final String name;
  final UserRole role;
  final String groupId;

  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    required this.groupId,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'role': role.name,
    'groupId': groupId,
  };

  factory AppUser.fromMap(Map<dynamic, dynamic> map) => AppUser(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? '',
    role: UserRole.values.firstWhere(
      (e) => e.name == map['role'],
      orElse: () => UserRole.tourist,
    ),
    groupId: map['groupId'] as String? ?? '',
  );
}

// Location

class MemberLocation {
  final String userId;
  final String name;
  final double lat;
  final double lng;
  final int timestamp;
  final int battery;
  final bool isSOS;
  final UserRole role;

  const MemberLocation({
    required this.userId,
    required this.name,
    required this.lat,
    required this.lng,
    required this.timestamp,
    this.battery = 100,
    this.isSOS = false,
    required this.role,
  });

  LatLng get latLng => LatLng(lat, lng);

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'name': name,
    'lat': lat,
    'lng': lng,
    'timestamp': timestamp,
    'battery': battery,
    'isSOS': isSOS,
    'role': role.name,
  };

  // Safe fromMap — every field null-safe
  factory MemberLocation.fromMap(Map<dynamic, dynamic> map) => MemberLocation(
    userId: map['userId'] as String? ?? '',
    name: map['name'] as String? ?? 'Unknown',
    lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
    lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
    timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
    battery: (map['battery'] as num?)?.toInt() ?? 100,
    isSOS: map['isSOS'] as bool? ?? false,
    role: UserRole.values.firstWhere(
      (e) => e.name == (map['role'] as String?),
      orElse: () => UserRole.tourist,
    ),
  );
}

// Alert

enum AlertType { sos, separation, lowBattery, guide }

class TouristAlert {
  final String id;
  final String userId;
  final String userName;
  final AlertType type;
  final String message;
  final int timestamp;
  final double? lat;
  final double? lng;
  bool acknowledged;

  TouristAlert({
    required this.id,
    required this.userId,
    required this.userName,
    required this.type,
    required this.message,
    required this.timestamp,
    this.lat,
    this.lng,
    this.acknowledged = false,
  });

  LatLng? get latLng => lat != null && lng != null ? LatLng(lat!, lng!) : null;

  Map<String, dynamic> toMap() => {
    'id': id,
    'userId': userId,
    'userName': userName,
    'type': type.name,
    'message': message,
    'timestamp': timestamp,
    'lat': lat,
    'lng': lng,
    'acknowledged': acknowledged,
  };

  factory TouristAlert.fromMap(String key, Map<dynamic, dynamic> map) =>
      TouristAlert(
        id: key,
        userId: map['userId'] as String? ?? '',
        userName: map['userName'] as String? ?? 'Unknown',
        type: AlertType.values.firstWhere(
          (e) => e.name == (map['type'] as String?),
          orElse: () => AlertType.sos,
        ),
        message: map['message'] as String? ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        lat: (map['lat'] as num?)?.toDouble(),
        lng: (map['lng'] as num?)?.toDouble(),
        acknowledged: map['acknowledged'] as bool? ?? false,
      );

  String get typeLabel {
    switch (type) {
      case AlertType.sos:
        return '🚨 SOS';
      case AlertType.separation:
        return '⚠️ Separated';
      case AlertType.lowBattery:
        return '🔋 Low Battery';
      case AlertType.guide:
        return '📢 Guide Alert';
    }
  }
}

// Chat Message

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final int timestamp;
  final UserRole senderRole;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    required this.senderRole,
  });

  Map<String, dynamic> toMap() => {
    'senderId': senderId,
    'senderName': senderName,
    'text': text,
    'timestamp': timestamp,
    'senderRole': senderRole.name,
  };

  factory ChatMessage.fromMap(String key, Map<dynamic, dynamic> map) =>
      ChatMessage(
        id: key,
        senderId: map['senderId'] as String? ?? '',
        senderName: map['senderName'] as String? ?? 'Unknown',
        text: map['text'] as String? ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        senderRole: UserRole.values.firstWhere(
          (e) => e.name == (map['senderRole'] as String?),
          orElse: () => UserRole.tourist,
        ),
      );
}

// Group

class TourGroup {
  final String id;
  final String name;
  final String guideId;
  final String guideName;
  final List<String> memberIds;
  final int createdAt;

  const TourGroup({
    required this.id,
    required this.name,
    required this.guideId,
    required this.guideName,
    required this.memberIds,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'guideId': guideId,
    'guideName': guideName,
    'memberIds': memberIds,
    'createdAt': createdAt,
  };

  factory TourGroup.fromMap(Map<dynamic, dynamic> map) => TourGroup(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? '',
    guideId: map['guideId'] as String? ?? '',
    guideName: map['guideName'] as String? ?? '',
    // memberIds can be a List OR a Map (Firebase pushes objects not arrays)
    memberIds: _parseMemberIds(map['memberIds']),
    createdAt: (map['createdAt'] as num?)?.toInt() ?? 0,
  );

  // Handles both List<dynamic> and Map<dynamic,dynamic> from Firebase
  static List<String> _parseMemberIds(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<String>().toList();
    }
    if (raw is Map) {
      // Firebase stores repeated .set() as Map keys
      return raw.values.whereType<String>().toList();
    }
    return [];
  }
}
