// lib/screens/tourist/tourist_sos_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vibration/vibration.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../services/location_service.dart';
import '../../utils/app_theme.dart';
import '../../widgets/common_widgets.dart';

class TouristSOSScreen extends StatefulWidget {
  final AppUser user;
  final String? groupId;
  final LocationService locationService;
  final FirebaseService firebaseService;

  const TouristSOSScreen({
    super.key,
    required this.user,
    required this.groupId,
    required this.locationService,
    required this.firebaseService,
  });

  @override
  State<TouristSOSScreen> createState() => _TouristSOSScreenState();
}

class _TouristSOSScreenState extends State<TouristSOSScreen> {
  bool _sosSent = false;
  bool _loading = false;
  List<TouristAlert> _recentAlerts = [];
  StreamSubscription? _alertsSub;

  @override
  void initState() {
    super.initState();
    if (widget.groupId != null) {
      _alertsSub = widget.firebaseService.alertsStream(widget.groupId!).listen((
        alerts,
      ) {
        if (!mounted) return;
        setState(() => _recentAlerts = alerts.take(10).toList());
      }, onError: (_) {});
    }
  }

  Future<void> _triggerSOS() async {
    if (widget.groupId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Join a group first to send SOS')),
      );
      return;
    }

    // Show persistent "Sending SOS..." snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sending SOS...'),
        duration: Duration(days: 1), // stays until dismissed
      ),
    );

    setState(() => _loading = true);

    // Vibrate SOS pattern
    Vibration.vibrate(pattern: [0, 300, 100, 300, 100, 1000]);

    final pos = await widget.locationService.getCurrentPosition();

    await widget.firebaseService.triggerSOS(
      widget.groupId!,
      widget.user,
      pos?.latitude ?? 0,
      pos?.longitude ?? 0,
    );

    if (!mounted) return;
    setState(() {
      _sosSent = true;
      _loading = false;
    });

    // Hide the "Sending SOS..." snackbar
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    // Show confirmation dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.emergency, color: AppColors.danger),
            const SizedBox(width: 8),
            Text(
              'SOS Sent!',
              style: GoogleFonts.nunito(
                fontWeight: FontWeight.w800,
                color: AppColors.danger,
              ),
            ),
          ],
        ),
        content: Text(
          'Your guide has been alerted with your location. Stay where you are.',
          style: GoogleFonts.nunito(),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              Navigator.pop(context);

              // ✅ Show success snackbar after dialog closes
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('SOS successfully sent!'),
                  backgroundColor: Colors.green,
                  duration: Duration(seconds: 3),
                ),
              );

              // Optional: vibration buzz for tactile confirmation
              Vibration.vibrate(duration: 300);
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmSOS() async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              'Send SOS?',
              style: GoogleFonts.nunito(fontWeight: FontWeight.w800),
            ),
            content: Text(
              'This will immediately alert your guide with your current location.',
              style: GoogleFonts.nunito(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Send SOS'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  void dispose() {
    _alertsSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _loading
                ? null
                : () async {
                    final confirm = await _confirmSOS();
                    if (confirm) _triggerSOS();
                  },
            child: _loading
                ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Icon(Icons.emergency, color: Colors.white, size: 28),
                      SizedBox(width: 12),
                      Text(
                        'Send SOS',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 24),
          Text(
            'Recent Alerts',
            style: GoogleFonts.nunito(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _recentAlerts.isEmpty
                ? Center(
                    child: Text(
                      'No alerts yet',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _recentAlerts.length,
                    itemBuilder: (_, i) {
                      final alert = _recentAlerts[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: const Icon(
                            Icons.warning,
                            color: AppColors.danger,
                          ),
                          title: Text(alert.message),
                          subtitle: Text(
                            alert.timestamp.toString(),
                            style: GoogleFonts.nunito(fontSize: 12),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
