// lib/services/firebase_service.dart
import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../utils/app_constants.dart';

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseDatabase _db = FirebaseDatabase.instance;
  final _uuid = const Uuid();

  // Helpers

  DatabaseReference _groupRef(String groupId) =>
      _db.ref('${AppConstants.groupsPath}/$groupId');

  DatabaseReference _locationRef(String groupId, String userId) => _db.ref(
    '${AppConstants.groupsPath}/$groupId/${AppConstants.locationsPath}/$userId',
  );

  DatabaseReference _alertsRef(String groupId) =>
      _db.ref('${AppConstants.groupsPath}/$groupId/${AppConstants.alertsPath}');

  DatabaseReference _chatRef(String groupId) =>
      _db.ref('${AppConstants.groupsPath}/$groupId/${AppConstants.chatPath}');

  // ─── Group Management ─────────────────────────────────────────────────────

  Future<TourGroup> createGroup(String groupName, AppUser guide) async {
    final id = _uuid.v4().substring(0, 8).toUpperCase();
    final group = TourGroup(
      id: id,
      name: groupName,
      guideId: guide.id,
      guideName: guide.name,
      memberIds: [guide.id],
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    // ✅ Store memberIds as a Map so Firebase won't turn it into a sparse array
    final data = group.toMap();
    data['memberIds'] = {guide.id: guide.id};
    await _groupRef(id).set(data);
    return group;
  }

  Future<bool> joinGroup(String groupId, AppUser user) async {
    try {
      final snap = await _groupRef(groupId).get();
      if (!snap.exists) return false;
      // ✅ Add member as Map entry (consistent with createGroup)
      await _groupRef(groupId).child('memberIds').child(user.id).set(user.id);
      await _groupRef(
        groupId,
      ).child(AppConstants.membersPath).child(user.id).set(user.toMap());
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<TourGroup?> groupStream(String groupId) {
    return _groupRef(groupId).onValue.map((event) {
      if (!event.snapshot.exists) return null;
      try {
        final data = event.snapshot.value as Map<dynamic, dynamic>;
        return TourGroup.fromMap(data);
      } catch (_) {
        return null;
      }
    });
  }

  // ─── Location ─────────────────────────────────────────────────────────────

  Future<void> updateLocation(String groupId, MemberLocation location) async {
    try {
      await _locationRef(groupId, location.userId).set(location.toMap());
    } catch (_) {}
  }

  // ✅ Stream with full error handling — never crashes the app
  Stream<List<MemberLocation>> locationsStream(String groupId) {
    return _db
        .ref(
          '${AppConstants.groupsPath}/$groupId/${AppConstants.locationsPath}',
        )
        .onValue
        .map((event) {
          if (!event.snapshot.exists) return <MemberLocation>[];
          try {
            final data = event.snapshot.value as Map<dynamic, dynamic>;
            final result = <MemberLocation>[];
            for (final entry in data.entries) {
              try {
                if (entry.value is Map) {
                  result.add(
                    MemberLocation.fromMap(
                      entry.value as Map<dynamic, dynamic>,
                    ),
                  );
                }
              } catch (_) {
                // Skip malformed entries — don't crash the stream
              }
            }
            return result;
          } catch (_) {
            return <MemberLocation>[];
          }
        })
        .handleError((_) => <MemberLocation>[]); // ✅ stream-level error guard
  }

  // ─── Alerts ───────────────────────────────────────────────────────────────

  Future<void> sendAlert(String groupId, TouristAlert alert) async {
    try {
      await _alertsRef(groupId).child(alert.id).set(alert.toMap());
    } catch (_) {}
  }

  Future<void> triggerSOS(
    String groupId,
    AppUser user,
    double lat,
    double lng,
  ) async {
    try {
      final id = _uuid.v4();
      final alert = TouristAlert(
        id: id,
        userId: user.id,
        userName: user.name,
        type: AlertType.sos,
        message: '${user.name} triggered an SOS emergency!',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        lat: lat,
        lng: lng,
      );
      await sendAlert(groupId, alert);
      await _locationRef(groupId, user.id).update({'isSOS': true});
    } catch (_) {}
  }

  Future<void> triggerSeparation(
    String groupId,
    AppUser user,
    double lat,
    double lng,
    double distanceMeters,
  ) async {
    try {
      final id = _uuid.v4();
      final alert = TouristAlert(
        id: id,
        userId: user.id,
        userName: user.name,
        type: AlertType.separation,
        message:
            '${user.name} is ${distanceMeters.toStringAsFixed(0)}m from the group!',
        timestamp: DateTime.now().millisecondsSinceEpoch,
        lat: lat,
        lng: lng,
      );
      await sendAlert(groupId, alert);
    } catch (_) {}
  }

  Future<void> acknowledgeAlert(String groupId, String alertId) async {
    try {
      await _alertsRef(groupId).child(alertId).update({'acknowledged': true});
    } catch (_) {}
  }

  // ✅ alertsStream with per-entry error handling
  Stream<List<TouristAlert>> alertsStream(String groupId) {
    return _alertsRef(groupId).onValue
        .map((event) {
          if (!event.snapshot.exists) return <TouristAlert>[];
          try {
            final data = event.snapshot.value as Map<dynamic, dynamic>;
            final result = <TouristAlert>[];
            for (final entry in data.entries) {
              try {
                if (entry.value is Map) {
                  result.add(
                    TouristAlert.fromMap(
                      entry.key as String,
                      entry.value as Map<dynamic, dynamic>,
                    ),
                  );
                }
              } catch (_) {}
            }
            result.sort((a, b) => b.timestamp.compareTo(a.timestamp));
            return result;
          } catch (_) {
            return <TouristAlert>[];
          }
        })
        .handleError((_) => <TouristAlert>[]);
  }

  // ─── Members (joined but may not have location yet) ────────────────────────

  /// Group ඒකේ join කළ ඔක්කොම members — location නැතත් show කරනවා
  Stream<List<AppUser>> membersStream(String groupId) {
    return _db
        .ref('${AppConstants.groupsPath}/$groupId/${AppConstants.membersPath}')
        .onValue
        .map((event) {
          if (!event.snapshot.exists) return <AppUser>[];
          try {
            final data = event.snapshot.value as Map<dynamic, dynamic>;
            final result = <AppUser>[];
            for (final entry in data.entries) {
              try {
                if (entry.value is Map) {
                  result.add(
                    AppUser.fromMap(entry.value as Map<dynamic, dynamic>),
                  );
                }
              } catch (_) {}
            }
            return result;
          } catch (_) {
            return <AppUser>[];
          }
        })
        .handleError((_) => <AppUser>[]);
  }

  // ─── Chat ─────────────────────────────────────────────────────────────────

  Future<void> sendMessage(String groupId, ChatMessage message) async {
    try {
      final ref = _chatRef(groupId).push();
      await ref.set(message.toMap());
    } catch (_) {}
  }

  // ✅ chatStream with per-entry error handling
  Stream<List<ChatMessage>> chatStream(String groupId) {
    return _chatRef(groupId)
        .orderByChild('timestamp')
        .limitToLast(100)
        .onValue
        .map((event) {
          if (!event.snapshot.exists) return <ChatMessage>[];
          try {
            final data = event.snapshot.value as Map<dynamic, dynamic>;
            final result = <ChatMessage>[];
            for (final entry in data.entries) {
              try {
                if (entry.value is Map) {
                  result.add(
                    ChatMessage.fromMap(
                      entry.key as String,
                      entry.value as Map<dynamic, dynamic>,
                    ),
                  );
                }
              } catch (_) {}
            }
            result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
            return result;
          } catch (_) {
            return <ChatMessage>[];
          }
        })
        .handleError((_) => <ChatMessage>[]);
  }

  // ─── Cleanup ──────────────────────────────────────────────────────────────

  Future<void> removeLocation(String groupId, String userId) async {
    try {
      await _locationRef(groupId, userId).remove();
    } catch (_) {}
  }

  // ─── Tourist Group Persistence ────────────────────────────────────────────

  /// Tourist ඒකෙ current groupId Firebase ඒකේ save කරනවා
  Future<void> saveTouristGroup(String userId, String groupId) async {
    try {
      await _db.ref('users/$userId').update({'currentGroupId': groupId});
    } catch (_) {}
  }

  /// Tourist ඒකෙ last joined groupId Firebase ඒකෙන් load කරනවා
  Future<String?> getTouristGroup(String userId) async {
    try {
      final snap = await _db.ref('users/$userId/currentGroupId').get();
      if (!snap.exists) return null;
      return snap.value as String?;
    } catch (_) {
      return null;
    }
  }

  // ─── User Groups (Guide) ──────────────────────────────────────────

  /// Guide create කරන group Firebase ඒකේ users/{uid}/groups ඒකෙ save කරනවා
  Future<void> saveGroupToUser(
    String userId,
    String groupId,
    String groupName,
  ) async {
    try {
      await _db.ref('users/$userId/groups/$groupId').set({
        'groupId': groupId,
        'groupName': groupName,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  /// Guide ඒකෙ කලින් create කළ groups ඔක්කොම load කරනවා
  Future<List<Map<String, dynamic>>> getUserGroups(String userId) async {
    try {
      final snap = await _db.ref('users/$userId/groups').get();
      if (!snap.exists) return [];
      final data = snap.value as Map<dynamic, dynamic>;
      final list = data.entries.map((e) {
        final v = e.value as Map<dynamic, dynamic>;
        return <String, dynamic>{
          'groupId': v['groupId'] as String,
          'groupName': v['groupName'] as String,
          'createdAt': (v['createdAt'] as num).toInt(),
        };
      }).toList();
      list.sort(
        (a, b) => (b['createdAt'] as int).compareTo(a['createdAt'] as int),
      );
      return list;
    } catch (_) {
      return [];
    }
  }

  // ─── Hardware Device Pairing (Dynamic IoT Device Binding) ──────────────────

  /// Link an IoT Hardware Device (e.g. DEV-01) to the logged-in Tourist
  Future<bool> pairHardwareDevice({
    required String deviceId,
    required AppUser user,
    required String groupId,
  }) async {
    try {
      await _db.ref('devices/$deviceId').update({
        'deviceId': deviceId,
        'userId': user.id,
        'userName': user.name,
        'groupId': groupId,
        'pairedAt': DateTime.now().millisecondsSinceEpoch,
        'status': 'online',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Update the active group on the paired Hardware Device
  Future<void> updateDeviceGroup(String deviceId, String groupId) async {
    try {
      await _db.ref('devices/$deviceId').update({
        'groupId': groupId,
      });
    } catch (_) {}
  }

  /// Unpair an IoT Hardware Device
  Future<void> unpairHardwareDevice(String deviceId) async {
    try {
      await _db.ref('devices/$deviceId').update({
        'userId': '',
        'userName': '',
        'groupId': '',
        'status': 'unpaired',
      });
    } catch (_) {}
  }

  /// Check if a device is currently paired
  Future<Map<String, dynamic>?> getDeviceStatus(String deviceId) async {
    try {
      final snap = await _db.ref('devices/$deviceId').get();
      if (!snap.exists) return null;
      return Map<String, dynamic>.from(snap.value as Map);
    } catch (_) {
      return null;
    }
  }
}

