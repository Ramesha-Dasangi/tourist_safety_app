// lib/utils/app_constants.dart
class AppConstants {
  // ─── Firebase Paths ──────────────────────────────────────────────
  static const String groupsPath = "groups";
  static const String membersPath = "members";
  static const String locationsPath = "locations";
  static const String alertsPath = "alerts";
  static const String chatPath = "chat";

  // ─── Common Keys ─────────────────────────────────────────────────
  static const String isSOSKey = "isSOS";
  static const String acknowledgedKey = "acknowledged";
  static const String timestampKey = "timestamp";
  static const String userIdKey = "userId";
  static const String userNameKey = "userName";

  // Map
  static const double defaultZoom = 15.0;
  static const double groupZoom = 14.0;
  static const double separationThreshold = 100.0;
}
