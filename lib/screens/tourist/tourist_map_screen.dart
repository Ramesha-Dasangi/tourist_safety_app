// lib/screens/tourist/tourist_map_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../services/location_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

MemberLocation? _firstWhere(
  List<MemberLocation> list,
  bool Function(MemberLocation) test,
) {
  for (final item in list) {
    if (test(item)) return item;
  }
  return null;
}

class TouristMapScreen extends StatefulWidget {
  final AppUser user;
  final String groupId;

  const TouristMapScreen({
    super.key,
    required this.user,
    required this.groupId,
  });

  @override
  State<TouristMapScreen> createState() => _TouristMapScreenState();
}

class _TouristMapScreenState extends State<TouristMapScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  final _firebase = FirebaseService();
  final _location = LocationService();

  GoogleMapController? _mapController;
  List<MemberLocation> _members = [];
  LatLng? _myLatLng; // ✅ phone GPS position (directly tracked here)
  Set<Marker> _markers = {};
  bool _isSeparated = false;
  double? _distanceToGuide;
  bool _centeredOnce = false;
  bool _gpsPermissionOk =
      false; // ✅ permission OK වූ ගමන් spinner වෙනස් message

  StreamSubscription? _membersSub;
  StreamSubscription<Position>? _gpsSub;

  @override
  void initState() {
    super.initState();
    _listenToMembers();
    // Hardware device mode නොවෙනම් directly GPS track කරනවා
    if (!_location.isHardwareDevice) {
      _startDirectGPS();
    }
  }

  // ── Direct Phone GPS ────────────────────────────────────────────
  // tourist_main_screen.dart ෙ startTracking() Firebase ෙ write කරනවා
  // ඒකට parallel ව map ෙ ම ත් GPS stream listen කරනවා — faster UI update
  void _startDirectGPS() async {
    // Step 1: Permission check
    final ok = await _location.requestPermissions();
    if (!ok || !mounted) return;
    setState(() => _gpsPermissionOk = true); // ✅ spinner message update

    // Step 2: Stream ෙ ම first event use කරනවා (getCurrentPosition skip)
    // distanceFilter: 0 — move නොකළත් immediately first position දෙනවා
    // accuracy: lowest → fastest first fix, ඊට පස්සේ high accuracy ෙ update
    _gpsSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 0,
          ),
        ).listen(
          (pos) {
            if (!mounted) return;
            _onNewPosition(pos);
            // First fix ලැබුණාට පස්සේ distanceFilter change කරන්න බෑ stream ෙ
            // ඒ නිසා _centeredOnce flag use කරලා camera ඒ ම move නොකරනවා
          },
          onError: (e) {
            if (!mounted) return;
            _showSnack('Location error: check GPS settings');
          },
        );
  }

  void _onNewPosition(Position pos) {
    final latlng = LatLng(pos.latitude, pos.longitude);

    // ✅ Firebase ෙ ද write කරනවා (main_screen ෙ write ෙ duplicate නමුත් guarantee)
    final loc = MemberLocation(
      userId: widget.user.id,
      name: widget.user.name,
      lat: pos.latitude,
      lng: pos.longitude,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      role: widget.user.role,
    );
    _firebase.updateLocation(widget.groupId, loc);

    setState(() => _myLatLng = latlng);

    // ✅ First GPS fix ෙ ම map center කරනවා
    if (!_centeredOnce) {
      _centeredOnce = true;
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(latlng, AppConstants.defaultZoom),
      );
    }

    // separation check update
    _checkSeparationWithPos(pos.latitude, pos.longitude);
  }

  // ── Firebase Members Stream ──────────────────────────────────────
  void _listenToMembers() {
    _membersSub = _firebase.locationsStream(widget.groupId).listen((locations) {
      if (!mounted) return;
      _updateMarkers(locations);
      setState(() => _members = locations);

      // Hardware mode: Firebase ෙ ඉඳන් tourist position center
      if (_location.isHardwareDevice && !_centeredOnce) {
        final me = _firstWhere(locations, (l) => l.userId == widget.user.id);
        if (me != null) {
          _centeredOnce = true;
          _mapController?.animateCamera(
            CameraUpdate.newLatLngZoom(me.latLng, AppConstants.defaultZoom),
          );
        }
      }
    });
  }

  void _updateMarkers(List<MemberLocation> locations) {
    if (!mounted) return;
    final markers = <Marker>{};

    // ✅ Firebase stream ෙ ඉඳන් ඔක්කොම members markers
    for (final loc in locations) {
      final isMe = loc.userId == widget.user.id;
      final isGuide = loc.role == UserRole.guide;
      markers.add(
        Marker(
          markerId: MarkerId(loc.userId),
          position: loc.latLng,
          onTap: () =>
              _mapController?.showMarkerInfoWindow(MarkerId(loc.userId)),
          infoWindow: InfoWindow(
            title: '${loc.name}${isMe ? ' (You)' : ''}',
            snippet: isGuide ? '👨‍💼 Guide' : '🎒 Tourist',
            onTap: () => isGuide ? _navigateToGuide() : null,
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            loc.isSOS
                ? BitmapDescriptor.hueRed
                : isGuide
                ? BitmapDescriptor.hueBlue
                : isMe
                ? BitmapDescriptor.hueCyan
                : BitmapDescriptor.hueGreen,
          ),
          zIndex: isMe ? 2 : 1,
        ),
      );
    }

    // ✅ Phone GPS mode: Firebase ෙ write delay ෙකෙ — locally ම tourist marker add
    // (Firebase stream ෙ tourist marker ලැබෙනකම් interim marker)
    if (!_location.isHardwareDevice && _myLatLng != null) {
      final alreadyInStream = locations.any((l) => l.userId == widget.user.id);
      if (!alreadyInStream) {
        markers.add(
          Marker(
            markerId: MarkerId(widget.user.id),
            position: _myLatLng!,
            onTap: () =>
                _mapController?.showMarkerInfoWindow(MarkerId(widget.user.id)),
            infoWindow: InfoWindow(
              title: '${widget.user.name} (You)',
              snippet: '🎒 Tourist',
            ),
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueCyan,
            ),
            zIndex: 2,
          ),
        );
      }
    }

    setState(() => _markers = markers);
  }

  void _checkSeparationWithPos(double myLat, double myLng) {
    final guides = _members.where((l) => l.role == UserRole.guide).toList();
    if (guides.isEmpty) return;
    final dist = _location.calculateDistance(
      myLat,
      myLng,
      guides.first.lat,
      guides.first.lng,
    );
    if (!mounted) return;
    setState(() {
      _distanceToGuide = dist;
      _isSeparated = dist > AppConstants.separationThreshold;
    });
  }

  // ── Button Actions ───────────────────────────────────────────────

  void _onMyLocationTap() {
    if (_location.isHardwareDevice) {
      final me = _firstWhere(_members, (m) => m.userId == widget.user.id);
      if (me != null) {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(me.latLng, AppConstants.defaultZoom),
        );
      } else {
        _showSnack('Device location not available yet');
      }
    } else {
      if (_myLatLng != null) {
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(_myLatLng!, AppConstants.defaultZoom),
        );
      } else {
        _showSnack('Getting your location...');
      }
    }
  }

  void _onCenterGroupTap() {
    if (_members.isEmpty) {
      _showSnack('No members online yet');
      return;
    }
    if (_members.length == 1) {
      _mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(
          _members.first.latLng,
          AppConstants.defaultZoom,
        ),
      );
      return;
    }
    final lats = _members.map((m) => m.lat).toList();
    final lngs = _members.map((m) => m.lng).toList();
    _mapController?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            lats.reduce((a, b) => a < b ? a : b),
            lngs.reduce((a, b) => a < b ? a : b),
          ),
          northeast: LatLng(
            lats.reduce((a, b) => a > b ? a : b),
            lngs.reduce((a, b) => a > b ? a : b),
          ),
        ),
        80,
      ),
    );
  }

  void _navigateToGuide() async {
    final guides = _members.where((m) => m.role == UserRole.guide).toList();
    if (guides.isEmpty) {
      _showSnack('Guide location not available');
      return;
    }
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=${guides.first.lat},${guides.first.lng}'
      '&travelmode=walking',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.nunito()),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _membersSub?.cancel();
    _gpsSub?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Group: ${widget.groupId}'),
        actions: [
          if (_isSeparated)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: StatusChip(
                label: 'SEPARATED',
                color: AppColors.danger,
                icon: Icons.warning,
              ),
            ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.small(
            heroTag: 'fab_my_loc',
            onPressed: _onMyLocationTap,
            backgroundColor: Colors.white,
            elevation: 4,
            child: Icon(
              Icons.my_location,
              color: _location.isHardwareDevice
                  ? Colors.orange
                  : (_myLatLng != null
                        ? AppColors.touristPrimary
                        : Colors.grey), // grey = GPS fix pending
            ),
          ),
          const SizedBox(height: 8),
          FloatingActionButton.small(
            heroTag: 'fab_group',
            onPressed: _onCenterGroupTap,
            backgroundColor: Colors.white,
            elevation: 4,
            child: const Icon(Icons.group, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          FloatingActionButton(
            heroTag: 'fab_nav',
            onPressed: _navigateToGuide,
            backgroundColor: AppColors.touristPrimary,
            elevation: 6,
            child: const Icon(Icons.navigation, color: Colors.white),
          ),
          const SizedBox(height: 16),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: (c) {
              _mapController = c;
              // Map ready — already got position? center now
              if (_myLatLng != null && !_centeredOnce) {
                _centeredOnce = true;
                c.animateCamera(
                  CameraUpdate.newLatLngZoom(
                    _myLatLng!,
                    AppConstants.defaultZoom,
                  ),
                );
              }
            },
            initialCameraPosition: CameraPosition(
              target: _myLatLng ?? const LatLng(6.9271, 79.8612),
              zoom: AppConstants.defaultZoom,
            ),
            markers: _markers,
            myLocationEnabled: !_location.isHardwareDevice,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),

          // ── Loading indicator: GPS fix pending ──
          if (!_location.isHardwareDevice && _myLatLng == null)
            Positioned(
              top: 70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _gpsPermissionOk
                            ? 'Waiting for GPS signal...' // permission ok, fix pending
                            : 'Requesting location permission...',
                        style: GoogleFonts.nunito(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Status bar
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: _StatusBar(
              membersOnline: _members.length,
              distanceToGuide: _distanceToGuide,
              isSeparated: _isSeparated,
            ),
          ),

          // Separation warning
          if (_isSeparated)
            Positioned(
              bottom: 100,
              left: 16,
              right: 80,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.danger.withOpacity(0.15),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_rounded, color: AppColors.danger),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'You are separated!',
                            style: GoogleFonts.nunito(
                              fontWeight: FontWeight.w700,
                              color: AppColors.danger,
                              fontSize: 13,
                            ),
                          ),
                          if (_distanceToGuide != null)
                            Text(
                              '${_distanceToGuide!.toStringAsFixed(0)}m from guide',
                              style: GoogleFonts.nunito(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _navigateToGuide,
                      child: Text(
                        'Go',
                        style: GoogleFonts.nunito(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Status Bar ───────────────────────────────────────────────────────────────

class _StatusBar extends StatelessWidget {
  final int membersOnline;
  final double? distanceToGuide;
  final bool isSeparated;

  const _StatusBar({
    required this.membersOnline,
    required this.distanceToGuide,
    required this.isSeparated,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.people_rounded,
            size: 16,
            color: isSeparated ? AppColors.danger : AppColors.touristPrimary,
          ),
          const SizedBox(width: 6),
          Text(
            '$membersOnline online',
            style: GoogleFonts.nunito(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (distanceToGuide != null) ...[
            const SizedBox(width: 12),
            const Icon(Icons.tour, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Text(
              '${distanceToGuide!.toStringAsFixed(0)}m to guide',
              style: GoogleFonts.nunito(
                fontSize: 12,
                color: isSeparated ? AppColors.danger : AppColors.textSecondary,
                fontWeight: isSeparated ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
