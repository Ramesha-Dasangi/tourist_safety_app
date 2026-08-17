// lib/services/session_service.dart
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class SessionService {
  static final SessionService _instance = SessionService._internal();
  factory SessionService() => _instance;
  SessionService._internal();

  AppUser? currentUser;
  String? currentGroupId;

  static const _keyId = 'user_id';
  static const _keyName = 'user_name';
  static const _keyRole = 'user_role';
  static const _keyGroup = 'group_id';

  Future<void> saveSession(AppUser user, String groupId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyId, user.id);
    await prefs.setString(_keyName, user.name);
    await prefs.setString(_keyRole, user.role.name);
    await prefs.setString(_keyGroup, groupId);
    currentUser = user;
    currentGroupId = groupId;
  }

  Future<bool> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_keyId);
    final name = prefs.getString(_keyName);
    final role = prefs.getString(_keyRole);
    final group = prefs.getString(_keyGroup) ?? ''; // ✅ null නම් '' දාන්න

    if (id == null || name == null || role == null)
      return false; // ✅ group check නෑ

    try {
      currentUser = AppUser(
        id: id,
        name: name,
        role: UserRole.values.firstWhere(
          (e) => e.name == role,
          orElse: () => UserRole.tourist,
        ),
        groupId: group,
      );
      currentGroupId = group;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    currentUser = null;
    currentGroupId = null;
  }

  String generateUserId() => const Uuid().v4();
}
