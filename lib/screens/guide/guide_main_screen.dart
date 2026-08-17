// lib/screens/guide/guide_main_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../services/location_service.dart';
import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import 'guide_map_screen.dart';
import 'guide_alerts_screen.dart';
import 'guide_members_screen.dart';
import 'guide_create_group_screen.dart';
import '../shared/chat_screen.dart';
import '../shared/login_screen.dart';
import '../../utils/app_theme.dart';

class GuideMainScreen extends StatefulWidget {
  final AppUser user;
  const GuideMainScreen({super.key, required this.user});

  @override
  State<GuideMainScreen> createState() => _GuideMainScreenState();
}

class _GuideMainScreenState extends State<GuideMainScreen> {
  int _currentIndex = 0;
  late AppUser _guide;
  String? _groupId;
  List<Map<String, dynamic>> _previousGroups = [];
  bool _loadingGroups = false;
  int _unreadAlerts = 0;

  final _firebase = FirebaseService();
  final _location = LocationService();
  final _auth = AuthService();
  final _session = SessionService();

  StreamSubscription? _alertsSub;
  StreamSubscription? _locationSub;

  @override
  void initState() {
    super.initState();
    _guide = widget.user;
    if (widget.user.groupId.isNotEmpty) {
      _loadPreviousGroups();
      _setupGroup(widget.user.groupId);
    } else {
      _loadPreviousGroups();
    }
  }

  // Load past groups to guide using firebase
  Future<void> _loadPreviousGroups() async {
    setState(() => _loadingGroups = true);
    final groups = await _firebase.getUserGroups(_guide.id);
    if (!mounted) return;
    setState(() {
      _previousGroups = groups;
      _loadingGroups = false;
    });
  }

  // Show previous groups dialogs
  void _showPreviousGroupsDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.history, color: AppColors.guidePrimary),
            const SizedBox(width: 8),
            Text(
              'Your Groups',
              style: GoogleFonts.nunito(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: _loadingGroups
              ? const Center(child: CircularProgressIndicator())
              : _previousGroups.isEmpty
              ? Text(
                  'No previous groups found.',
                  style: GoogleFonts.nunito(color: AppColors.textSecondary),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: _previousGroups.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final g = _previousGroups[i];
                    final isActive = g['groupId'] == _groupId;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: isActive
                            ? AppColors.guidePrimary
                            : AppColors.guideSurface,
                        child: Icon(
                          Icons.tour,
                          size: 18,
                          color: isActive
                              ? Colors.white
                              : AppColors.guidePrimary,
                        ),
                      ),
                      title: Text(
                        g['groupName'] as String,
                        style: GoogleFonts.nunito(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        'Code: ${g['groupId']}',
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: isActive
                          ? const Icon(
                              Icons.check_circle,
                              color: AppColors.guidePrimary,
                            )
                          : TextButton(
                              onPressed: () {
                                Navigator.pop(ctx);
                                _switchGroup(g['groupId'] as String);
                              },
                              child: Text(
                                'Switch',
                                style: GoogleFonts.nunito(
                                  color: AppColors.guidePrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ✅ 4c — Guide ඒකෙ active group switch කරනවා
  void _switchGroup(String groupId) async {
    _guide = AppUser(
      id: _guide.id,
      name: _guide.name,
      role: _guide.role,
      groupId: groupId,
    );
    await _session.saveSession(_guide, groupId);
    if (!mounted) return;
    _setupGroup(groupId);
  }

  void _setupGroup(String groupId) {
    setState(() => _groupId = groupId);

    _location.startTracking(
      user: _guide,
      groupId: groupId,
      onPositionUpdate: (_) {},
    );

    _alertsSub?.cancel();
    _alertsSub = _firebase.alertsStream(groupId).listen((alerts) {
      if (!mounted) return;
      final unacked = alerts
          .where((a) => !a.acknowledged && a.type == AlertType.sos)
          .length;
      setState(() => _unreadAlerts = unacked);
    }, onError: (_) {});
  }

  void _onGroupCreated(TourGroup group) async {
    _guide = AppUser(
      id: _guide.id,
      name: _guide.name,
      role: _guide.role,
      groupId: group.id,
    );

    await _session.saveSession(_guide, group.id);
    if (!mounted) return;

    // ✅ New group create කළාට පස්සේ list reload කරනවා
    await _loadPreviousGroups();

    setState(() => _currentIndex = 0);
    _setupGroup(group.id);
  }

  @override
  void dispose() {
    _alertsSub?.cancel();
    _locationSub?.cancel();
    if (_groupId != null) {
      _location.stopTracking(_groupId!, _guide.id);
    }
    super.dispose();
  }

  List<Widget> get _screens => [
    _groupId != null
        ? GuideMapScreen(guide: _guide, groupId: _groupId!)
        : GuideCreateGroupScreen(
            guide: _guide,
            onGroupCreated: _onGroupCreated,
          ),
    _groupId != null
        ? GuideAlertsScreen(groupId: _groupId!, firebase: _firebase)
        : _placeholder('Alerts'),
    _groupId != null
        ? GuideMembersScreen(groupId: _groupId!, firebase: _firebase)
        : _placeholder('Members'),
    _groupId != null
        ? ChatScreen(currentUser: _guide, groupId: _groupId!)
        : _placeholder('Chat'),
  ];

  Widget _placeholder(String name) => Center(
    child: Text(
      'Create a group first\nto access $name',
      textAlign: TextAlign.center,
      style: GoogleFonts.nunito(color: AppColors.textSecondary),
    ),
  );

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
      if (_groupId != null) _location.stopTracking(_groupId!, _guide.id);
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
        backgroundColor: AppColors.guidePrimary,
        title: Text(
          'SmartTour - Guide',
          style: GoogleFonts.nunito(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        actions: [
          // ✅ 4d — Previous groups history button
          IconButton(
            onPressed: _showPreviousGroupsDialog,
            icon: const Icon(Icons.history, color: Colors.white),
            tooltip: 'Your groups',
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
                    Text(_guide.name),
                  ],
                ),
              ),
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
        indicatorColor: AppColors.guideSurface,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map, color: AppColors.guidePrimary),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _unreadAlerts > 0,
              label: Text('$_unreadAlerts'),
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: const Icon(
              Icons.notifications,
              color: AppColors.guidePrimary,
            ),
            label: 'Alerts',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outlined),
            selectedIcon: Icon(Icons.people, color: AppColors.guidePrimary),
            label: 'Members',
          ),
          const NavigationDestination(
            icon: Icon(Icons.chat_outlined),
            selectedIcon: Icon(Icons.chat, color: AppColors.guidePrimary),
            label: 'Chat',
          ),
        ],
      ),
    );
  }
}
