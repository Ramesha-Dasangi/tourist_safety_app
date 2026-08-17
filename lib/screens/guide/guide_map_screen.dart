// lib/screens/guide/guide_map_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

class GuideMapScreen extends StatefulWidget {
  final AppUser guide;
  final String groupId;

  const GuideMapScreen({super.key, required this.guide, required this.groupId});

  @override
  State<GuideMapScreen> createState() => _GuideMapScreenState();
}

class _GuideMapScreenState extends State<GuideMapScreen>
    with AutomaticKeepAliveClientMixin {
  // ✅ keep alive

  @override
  bool get wantKeepAlive => true;

  final _firebase = FirebaseService();
  GoogleMapController? _mapController;
  List<MemberLocation> _members = [];
  Set<Marker> _markers = {};
  int _sosCount = 0;

  StreamSubscription? _locationSub; // ✅ track subscription

  @override
  void initState() {
    super.initState();
    _listenToLocations();
  }

  void _listenToLocations() {
    _locationSub = _firebase.locationsStream(widget.groupId).listen((
      locations,
    ) {
      if (!mounted) return; // ✅ guard
      _updateMarkers(locations);
      setState(() {
        _members = locations;
        _sosCount = locations.where((l) => l.isSOS).length;
      });
    });
  }

  void _updateMarkers(List<MemberLocation> locations) {
    if (!mounted) return;
    final markers = <Marker>{};
    for (final loc in locations) {
      final isGuide = loc.userId == widget.guide.id;
      markers.add(
        Marker(
          markerId: MarkerId(loc.userId),
          position: loc.latLng,
          infoWindow: InfoWindow(
            title: '${loc.name}${isGuide ? ' (You)' : ''}',
            snippet: loc.isSOS ? '🚨 SOS Active!' : 'Battery: ${loc.battery}%',
          ),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            loc.isSOS
                ? BitmapDescriptor.hueRed
                : isGuide
                ? BitmapDescriptor.hueViolet
                : BitmapDescriptor.hueGreen,
          ),
          zIndex: loc.isSOS
              ? 3
              : isGuide
              ? 2
              : 1,
        ),
      );
    }
    setState(() => _markers = markers);
  }

  void _centerOnAll() {
    if (_members.isEmpty) return;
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

  void _copyGroupCode() {
    Clipboard.setData(ClipboardData(text: widget.groupId));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(
              'Code "${widget.groupId}" copied!',
              style: GoogleFonts.nunito(color: Colors.white),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _locationSub?.cancel(); // ✅ cancel stream properly
    _mapController?.dispose(); // ✅ dispose controller
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // ✅ required for KeepAlive
    final tourists = _members.where((m) => m.role == UserRole.tourist).length;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.tour, size: 18, color: AppColors.guidePrimary),
            const SizedBox(width: 6),
            Text(widget.groupId),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _copyGroupCode,
            icon: const Icon(Icons.copy_rounded),
            tooltip: 'Copy group code',
          ),
        ],
      ),
      body: Stack(
        children: [
          // Map
          GoogleMap(
            onMapCreated: (c) {
              _mapController = c;
              Future.delayed(const Duration(milliseconds: 500), _centerOnAll);
            },
            initialCameraPosition: const CameraPosition(
              target: LatLng(6.9271, 79.8612),
              zoom: AppConstants.groupZoom,
            ),
            markers: _markers,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),

          // Stats bar
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: _GuideStatsBar(tourists: tourists, sosCount: _sosCount),
          ),

          // SOS alert overlay
          if (_sosCount > 0)
            Positioned(
              bottom: 80,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.danger.withOpacity(0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.emergency,
                      color: AppColors.danger,
                      size: 28,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$_sosCount tourist${_sosCount > 1 ? 's' : ''} in emergency!',
                        style: GoogleFonts.nunito(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final sos = _members.where((m) => m.isSOS).first;
                        _mapController?.animateCamera(
                          CameraUpdate.newLatLngZoom(sos.latLng, 17),
                        );
                      },
                      child: Text(
                        'View',
                        style: GoogleFonts.nunito(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // FAB
          Positioned(
            bottom: 24,
            right: 16,
            child: FloatingActionButton(
              heroTag: 'guide_center',
              onPressed: _centerOnAll,
              backgroundColor: AppColors.guidePrimary,
              tooltip: 'Center on all members',
              child: const Icon(Icons.center_focus_strong, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStatsBar extends StatelessWidget {
  final int tourists;
  final int sosCount;

  const _GuideStatsBar({required this.tourists, required this.sosCount});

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
          _Stat(
            icon: Icons.backpack_rounded,
            label: '$tourists tourists',
            color: AppColors.touristPrimary,
          ),
          if (sosCount > 0) ...[
            const SizedBox(width: 14),
            _Stat(
              icon: Icons.emergency,
              label: '$sosCount SOS',
              color: AppColors.danger,
            ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const _Stat({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.nunito(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
