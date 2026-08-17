// lib/services/location_service.dart
// ✅ Updated: ESP8266 Hardware Device support add කළා
import 'dart:async';
import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../models/models.dart';
import '../utils/app_theme.dart';
import 'firebase_service.dart';

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final _firebase = FirebaseService();

  StreamSubscription<Position>? _positionSub;
  StreamSubscription? _separationSub;

  Position? lastPosition;

  // ════════════════════════════════════════════════════
  // ✅ NEW: Hardware Device Mode
  // ESP8266 ඒකෙ GPS data Firebase ඒකෙ push කරනවා නම්,
  // phone GPS use කරන්නේ නෑ — Firebase stream ඒකෙන් ම read කරනවා.
  // ════════════════════════════════════════════════════

  /// Hardware device (ESP8266) use කරන tourist ලා ට:
  /// ඒ device ඒකෙ userId Firebase ඒකෙ already push වෙනවා,
  /// ඒ නිසා phone GPS tracking start කරන්නේ නෑ.
  ///
  /// App ඒකෙ [startTracking] call කරන කොට [isHardwareDevice: true] pass කරන්න.
  bool _isHardwareDevice = false;

  /// Hardware device mode set/get
  bool get isHardwareDevice => _isHardwareDevice;
  void setHardwareMode(bool value) => _isHardwareDevice = value;

  // ─── Permissions ──────────────────────────────────────────────────────────

  Future<bool> requestPermissions() async {
    // Hardware device mode ඒකෙ phone GPS permission අවශ්‍ය නෑ
    if (_isHardwareDevice) return true;
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return false;
      }
      if (permission == LocationPermission.deniedForever) return false;
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─── Current Position ─────────────────────────────────────────────────────

  Future<Position?> getCurrentPosition() async {
    if (_isHardwareDevice) return null; // Hardware device ඒකෙ phone position නෑ
    try {
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      lastPosition = pos;
      return pos;
    } catch (_) {
      return null;
    }
  }

  // ─── Continuous Tracking ──────────────────────────────────────────────────

  /// [isHardwareDevice] = true නම් phone GPS skip කරලා
  /// ESP8266 ඒකෙ Firebase ඒකෙ push කරපු data ම use කරනවා.
  void startTracking({
    required AppUser user,
    required String groupId,
    required Function(Position) onPositionUpdate,
    bool isHardwareDevice = false,
  }) {
    _isHardwareDevice = isHardwareDevice;

    if (_isHardwareDevice) {
      // ✅ Hardware mode: phone GPS track කරන්නේ නෑ
      // ESP8266 ඒකෙ Firebase ෙ push කරනවා — app ඒකෙ stream ඒකෙන් ම read වෙනවා
      print('📡 Hardware device mode: ESP8266 GPS data use කරනවා');
      return;
    }

    // Phone GPS mode (default)
    _positionSub?.cancel();

    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );

    _positionSub = Geolocator.getPositionStream(locationSettings: settings)
        .listen((pos) async {
          lastPosition = pos;
          onPositionUpdate(pos);
          try {
            final location = MemberLocation(
              userId: user.id,
              name: user.name,
              lat: pos.latitude,
              lng: pos.longitude,
              timestamp: DateTime.now().millisecondsSinceEpoch,
              role: user.role,
            );
            await _firebase.updateLocation(groupId, location);
          } catch (_) {}
        }, onError: (_) {});
  }

  void stopTracking(String groupId, String userId) {
    _positionSub?.cancel();
    _positionSub = null;
    _separationSub?.cancel();
    _separationSub = null;
    if (!_isHardwareDevice) {
      try {
        _firebase.removeLocation(groupId, userId);
      } catch (_) {}
    }
  }

  // ─── Separation Detection ─────────────────────────────────────────────────

  /// Hardware mode ඒකෙ: phone lastPosition නෑ නිසා
  /// Firebase stream ඒකෙ tourist location ම use කරලා separation check කරනවා.
  void startSeparationCheck({
    required AppUser tourist,
    required String groupId,
    required Stream<List<MemberLocation>> locationsStream,
    required VoidCallback onSeparated,
    required VoidCallback onRejoined,
  }) {
    bool wasSeparated = false;

    _separationSub?.cancel();
    _separationSub = locationsStream.listen((locations) {
      // Hardware mode: tourist location Firebase ඒකෙ ම තියෙනවා
      final myLocation = _isHardwareDevice
          ? (() {
              for (final l in locations) {
                if (l.userId == tourist.id) return l;
              }
              return null;
            })()
          : null;

      final guide = locations.firstWhere(
        (l) => l.role == UserRole.guide,
        orElse: () => MemberLocation(
          userId: '',
          name: '',
          lat: _isHardwareDevice
              ? (myLocation?.lat ?? 0)
              : (lastPosition?.latitude ?? 0),
          lng: _isHardwareDevice
              ? (myLocation?.lng ?? 0)
              : (lastPosition?.longitude ?? 0),
          timestamp: 0,
          role: UserRole.guide,
        ),
      );

      // Tourist position
      final double touristLat = _isHardwareDevice
          ? (myLocation?.lat ?? 0)
          : (lastPosition?.latitude ?? 0);
      final double touristLng = _isHardwareDevice
          ? (myLocation?.lng ?? 0)
          : (lastPosition?.longitude ?? 0);

      if (touristLat == 0 && touristLng == 0) return;

      final distance = calculateDistance(
        touristLat,
        touristLng,
        guide.lat,
        guide.lng,
      );

      // lastPosition update (hardware mode ෙ approximate position)
      if (_isHardwareDevice && myLocation != null) {
        // fake Position object නොදෙන නිසා separation check ම use කරනවා
      }

      final isSeparated = distance > AppConstants.separationThreshold;

      if (isSeparated && !wasSeparated) {
        wasSeparated = true;
        onSeparated();
        _firebase.triggerSeparation(
          groupId,
          tourist,
          touristLat,
          touristLng,
          distance,
        );
      } else if (!isSeparated && wasSeparated) {
        wasSeparated = false;
        onRejoined();
      }
    }, onError: (_) {});
  }

  // ─── Distance Utilities ───────────────────────────────────────────────────

  double calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }

  static double haversine(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = _toRad(b.latitude - a.latitude);
    final dLng = _toRad(b.longitude - a.longitude);
    final x =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(a.latitude)) *
            cos(_toRad(b.latitude)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return r * 2 * atan2(sqrt(x), sqrt(1 - x));
  }

  static double _toRad(double deg) => deg * pi / 180;
}

typedef VoidCallback = void Function();

// Note: firstOrNull is available in Dart 3+ built-in (dart:core Iterable)
// tourist_map_screen.dart ෙ _firstWhere() helper function use කරනවා
