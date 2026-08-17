// lib/screens/tourist/tourist_main_screen.dart
// ✅ Updated: Hardware Device (ESP8266) mode support add කළා
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:vibration/vibration.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../services/location_service.dart';
import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import '../../utils/app_theme.dart';
import '../shared/chat_screen.dart';
import '../shared/login_screen.dart';
import 'tourist_map_screen.dart';
import 'tourist_sos_screen.dart';
import 'tourist_join_screen.dart';

class TouristMainScreen extends StatefulWidget {
  final AppUser user;
  const TouristMainScreen({super.key, required this.user});

  @override
  State<TouristMainScreen> createState() => _TouristMainScreenState();
}

class _TouristMainScreenState extends State<TouristMainScreen> {
  int _currentIndex = 0;
  late AppUser _user;
  String? _groupId;
  bool _isSeparated = false;
  int _unreadAlerts = 0;

  // ✅ NEW: Hardware device mode flag & paired Device ID
  bool _useHardwareDevice = false;
  String _pairedDeviceId = 'DEV-01';

  final _firebase = FirebaseService();
  final _location = LocationService();
  final _auth = AuthService();
  final _session = SessionService();

  StreamSubscription? _alertsSub;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
    _loadHardwarePreference(); // ✅ Saved preference load කරනවා
    if (widget.user.groupId.isNotEmpty) {
      _onGroupJoined(widget.user.groupId);
    } else {
      _restoreGroupFromFirebase();
    }
  }

  // ✅ Hardware preference load/save
  Future<void> _loadHardwarePreference() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _useHardwareDevice = prefs.getBool('use_hardware_device') ?? false;
      _pairedDeviceId = prefs.getString('paired_device_id') ?? 'DEV-01';
    });
  }

  Future<void> _saveHardwarePreference(bool value, [String? deviceId]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_hardware_device', value);
    if (deviceId != null) {
      await prefs.setString('paired_device_id', deviceId);
      setState(() => _pairedDeviceId = deviceId);
    }
  }

  Future<void> _restoreGroupFromFirebase() async {
    final savedGroupId = await _firebase.getTouristGroup(_user.id);
    if (!mounted) return;
    if (savedGroupId != null && savedGroupId.isNotEmpty) {
      final exists = await _firebase.joinGroup(savedGroupId, _user);
      if (!mounted) return;
      if (exists) {
        _onGroupJoined(savedGroupId);
      }
    }
  }

  void _onGroupJoined(String groupId) async {
    _user = AppUser(
      id: _user.id,
      name: _user.name,
      role: _user.role,
      groupId: groupId,
    );

    await _session.saveSession(_user, groupId);
    await _firebase.saveTouristGroup(_user.id, groupId);

    // ✅ If hardware device is paired, auto-sync the new group to the device!
    if (_useHardwareDevice && _pairedDeviceId.isNotEmpty) {
      await _firebase.updateDeviceGroup(_pairedDeviceId, groupId);
    }

    if (!mounted) return;

    setState(() {
      _groupId = groupId;
      _currentIndex = 0;
    });

    final ok = await _location.requestPermissions();
    if (!ok || !mounted) return;

    // ✅ Hardware device mode pass කරනවා
    _location.startTracking(
      user: _user,
      groupId: groupId,
      onPositionUpdate: (_) {},
      isHardwareDevice: _useHardwareDevice, // ✅ KEY CHANGE
    );

    _location.startSeparationCheck(
      tourist: _user,
      groupId: groupId,
      locationsStream: _firebase.locationsStream(groupId),
      onSeparated: () {
        if (!mounted) return;
        setState(() => _isSeparated = true);
        Vibration.vibrate(pattern: [0, 500, 500, 500]);
        _showSeparationBanner();
      },
      onRejoined: () {
        if (!mounted) return;
        setState(() => _isSeparated = false);
      },
    );

    _alertsSub?.cancel();
    _alertsSub = _firebase.alertsStream(groupId).listen((alerts) {
      if (!mounted) return;
      final unacked = alerts.where((a) => !a.acknowledged).length;
      setState(() => _unreadAlerts = unacked);
    }, onError: (_) {});
  }

  // ✅ Hardware mode pairing & toggle dialog
  void _showDeviceModeDialog() {
    final devIdController = TextEditingController(text: _pairedDeviceId);
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.device_hub, color: AppColors.touristPrimary),
              const SizedBox(width: 8),
              Text(
                'Location Source & Device',
                style: GoogleFonts.nunito(fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select how your live location is tracked:',
                  style: GoogleFonts.nunito(color: AppColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 14),
                // Phone GPS option
                _ModeOption(
                  icon: Icons.smartphone,
                  title: 'Phone GPS',
                  subtitle: 'Use phone built-in GPS',
                  selected: !_useHardwareDevice,
                  color: AppColors.touristPrimary,
                  onTap: () async {
                    setState(() => _useHardwareDevice = false);
                    await _saveHardwarePreference(false);
                    if (_pairedDeviceId.isNotEmpty) {
                      await _firebase.unpairHardwareDevice(_pairedDeviceId);
                    }
                    if (mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('📱 Switched to Phone GPS Mode! Device unlinked.'),
                          backgroundColor: AppColors.touristPrimary,
                        ),
                      );
                    }
                    if (_groupId != null) _onGroupJoined(_groupId!);
                  },
                ),
                const SizedBox(height: 10),
                // Hardware device option
                _ModeOption(
                  icon: Icons.router,
                  title: 'IoT Wearable Device (ESP8266)',
                  subtitle: 'Use Smart Tourist physical prototype',
                  selected: _useHardwareDevice,
                  color: Colors.orange,
                  onTap: () {
                    setDialogState(() {
                      _useHardwareDevice = true;
                    });
                  },
                ),
                if (_useHardwareDevice) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  Text(
                    'Device Pairing (Device ID):',
                    style: GoogleFonts.nunito(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: devIdController,
                    decoration: InputDecoration(
                      hintText: 'e.g. DEV-01',
                      prefixIcon: const Icon(Icons.memory, color: Colors.orange),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.link, size: 18),
                      label: Text('Link & Pair Device', style: GoogleFonts.nunito(fontWeight: FontWeight.w800)),
                      onPressed: () async {
                        final enteredId = devIdController.text.trim().toUpperCase();
                        if (enteredId.isEmpty) return;

                        await _saveHardwarePreference(true, enteredId);
                        final ok = await _firebase.pairHardwareDevice(
                          deviceId: enteredId,
                          user: _user,
                          groupId: _groupId ?? '',
                        );

                        if (mounted) {
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('✅ Device $enteredId linked to ${_user.name}!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          if (_groupId != null) _onGroupJoined(_groupId!);
                        }
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }


  void _showSeparationBanner() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.warning, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'You are separated from the group!',
                style: GoogleFonts.nunito(color: Colors.white),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.warning,
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _alertsSub?.cancel();
    if (_groupId != null) {
      _location.stopTracking(_groupId!, _user.id);
    }
    super.dispose();
  }

  List<Widget> get _screens => [
    _groupId != null
        ? TouristMapScreen(user: _user, groupId: _groupId!)
        : TouristJoinScreen(user: _user, onGroupJoined: _onGroupJoined),
    TouristSOSScreen(
      user: _user,
      groupId: _groupId,
      locationService: _location,
      firebaseService: _firebase,
    ),
    _groupId != null
        ? ChatScreen(currentUser: _user, groupId: _groupId!)
        : _noGroupPlaceholder('Chat'),
  ];

  Widget _noGroupPlaceholder(String name) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.group_add, size: 48, color: AppColors.border),
        const SizedBox(height: 12),
        Text(
          'Join a group first\nto access $name',
          textAlign: TextAlign.center,
          style: GoogleFonts.nunito(color: AppColors.textSecondary),
        ),
      ],
    ),
  );

  Future<void> _leaveGroup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.exit_to_app, color: Colors.orange),
            SizedBox(width: 8),
            Text('Leave Tour Group'),
          ],
        ),
        content: const Text(
          'Are you sure you want to finish/leave this tour group and join a new one?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave Group'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _alertsSub?.cancel();
      if (_groupId != null) {
        _location.stopTracking(_groupId!, _user.id);
      }

      // Clear group from session & Firebase
      _user = AppUser(id: _user.id, name: _user.name, role: _user.role, groupId: '');
      await _session.saveSession(_user, '');
      await _firebase.saveTouristGroup(_user.id, '');

      // Update hardware device group if paired
      if (_useHardwareDevice && _pairedDeviceId.isNotEmpty) {
        await _firebase.updateDeviceGroup(_pairedDeviceId, '');
      }

      setState(() {
        _groupId = null;
        _currentIndex = 0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Left tour group. Enter new group code to join next tour!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _alertsSub?.cancel();
      if (_groupId != null) _location.stopTracking(_groupId!, _user.id);
      
      // ✅ Auto-unpair hardware device on logout
      if (_useHardwareDevice && _pairedDeviceId.isNotEmpty) {
        await _firebase.unpairHardwareDevice(_pairedDeviceId);
      }

      await _session.clearSession();
      await _auth.signOut();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.touristPrimary,
        title: Text(
          'SmartTour - Tourist',
          style: GoogleFonts.nunito(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          // ✅ Device mode indicator + toggle button
          IconButton(
            onPressed: _showDeviceModeDialog,
            tooltip: 'Location source',
            icon: Icon(
              _useHardwareDevice ? Icons.router : Icons.smartphone,
              color: _useHardwareDevice ? Colors.orange : Colors.white,
            ),
          ),
          PopupMenuButton<void>(
            icon: const Icon(Icons.account_circle, color: Colors.white),
            itemBuilder: (context) => [
              PopupMenuItem<void>(
                enabled: false,
                child: Row(
                  children: [
                    const Icon(Icons.person, size: 20),
                    const SizedBox(width: 12),
                    Text(_user.name),
                  ],
                ),
              ),
              if (_groupId != null) ...[
                const PopupMenuDivider(),
                PopupMenuItem<void>(
                  onTap: _leaveGroup,
                  child: const Row(
                    children: [
                      Icon(Icons.swap_horiz, size: 20, color: Colors.orange),
                      SizedBox(width: 12),
                      Text('Switch / Leave Tour Group'),
                    ],
                  ),
                ),
              ],
              const PopupMenuDivider(),
              PopupMenuItem<void>(
                onTap: _logout,
                child: const Row(
                  children: [
                    Icon(Icons.logout, size: 20, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Logout', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.touristSurface,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map, color: AppColors.touristPrimary),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _isSeparated,
              backgroundColor: AppColors.danger,
              label: const Text('!'),
              child: const Icon(Icons.emergency_outlined),
            ),
            selectedIcon: const Icon(Icons.emergency, color: AppColors.danger),
            label: 'SOS',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _unreadAlerts > 0,
              label: Text('$_unreadAlerts'),
              child: const Icon(Icons.chat_outlined),
            ),
            selectedIcon: const Icon(
              Icons.chat,
              color: AppColors.touristPrimary,
            ),
            label: 'Chat',
          ),
        ],
      ),
    );
  }
}

// ✅ Helper widget for mode selection
class _ModeOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _ModeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
          color: selected ? color.withOpacity(0.08) : Colors.transparent,
        ),
        child: Row(
          children: [
            Icon(icon, color: selected ? color : Colors.grey, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.nunito(
                      fontWeight: FontWeight.w700,
                      color: selected ? color : Colors.black87,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.nunito(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle, color: color),
          ],
        ),
      ),
    );
  }
}
