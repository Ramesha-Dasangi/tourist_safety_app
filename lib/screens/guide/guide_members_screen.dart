// lib/screens/guide/guide_members_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../utils/app_theme.dart';

class GuideMembersScreen extends StatefulWidget {
  final String groupId;
  final FirebaseService firebase;

  const GuideMembersScreen({
    super.key,
    required this.groupId,
    required this.firebase,
  });

  @override
  State<GuideMembersScreen> createState() => _GuideMembersScreenState();
}

class _GuideMembersScreenState extends State<GuideMembersScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  // joined members (from /members path)
  List<AppUser> _joined = [];
  // live locations (from /locations path)
  List<MemberLocation> _locations = [];

  StreamSubscription? _membersSub;
  StreamSubscription? _locationsSub;

  @override
  void initState() {
    super.initState();

    // ✅ Stream 1 — /members — join කළ ඔක්කොම
    _membersSub = widget.firebase.membersStream(widget.groupId).listen((
      members,
    ) {
      if (!mounted) return;
      setState(() => _joined = members);
    }, onError: (_) {});

    // ✅ Stream 2 — /locations — live GPS data ඇති users
    _locationsSub = widget.firebase.locationsStream(widget.groupId).listen((
      locs,
    ) {
      if (!mounted) return;
      setState(() => _locations = locs);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _membersSub?.cancel();
    _locationsSub?.cancel();
    super.dispose();
  }

  void _navigateToMember(MemberLocation loc) async {
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${loc.lat},${loc.lng}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  // joined members + location data merge කරනවා
  // location නැති members ත් show කරනවා — "No location yet"
  List<_MemberEntry> get _merged {
    final locMap = {for (final l in _locations) l.userId: l};
    final result = <_MemberEntry>[];

    for (final member in _joined) {
      result.add(_MemberEntry(user: member, location: locMap[member.id]));
    }

    // location ඇතත් members path ඒකේ නැති users (guide itself etc.)
    for (final loc in _locations) {
      if (!result.any((e) => e.user.id == loc.userId)) {
        result.add(
          _MemberEntry(
            user: AppUser(
              id: loc.userId,
              name: loc.name,
              role: loc.role,
              groupId: widget.groupId,
            ),
            location: loc,
          ),
        );
      }
    }

    // Guide first, then tourists
    result.sort((a, b) {
      if (a.user.role == b.user.role) return 0;
      return a.user.role == UserRole.guide ? -1 : 1;
    });

    return result;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final entries = _merged;
    final guides = entries.where((e) => e.user.role == UserRole.guide).toList();
    final tourists = entries
        .where((e) => e.user.role == UserRole.tourist)
        .toList();
    final sosCount = _locations.where((l) => l.isSOS).length;
    final liveCount = _locations.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Group Members'),
        automaticallyImplyLeading: false,
      ),
      body: entries.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.group_add,
                    size: 56,
                    color: AppColors.border,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Waiting for tourists to join…',
                    style: GoogleFonts.nunito(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Summary
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.guideSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _SummaryItem(
                        label: 'Joined',
                        value: '${entries.length}',
                        icon: Icons.people,
                        color: AppColors.guidePrimary,
                      ),
                      _SummaryItem(
                        label: 'Live GPS',
                        value: '$liveCount',
                        icon: Icons.gps_fixed,
                        color: AppColors.success,
                      ),
                      _SummaryItem(
                        label: 'SOS',
                        value: '$sosCount',
                        icon: Icons.emergency,
                        color: AppColors.danger,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (guides.isNotEmpty) ...[
                  _Label('Guide'),
                  ...guides.map(
                    (e) => _MemberCard(
                      entry: e,
                      onNavigate: e.location != null
                          ? () => _navigateToMember(e.location!)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (tourists.isNotEmpty) ...[
                  _Label('Tourists (${tourists.length})'),
                  ...tourists.map(
                    (e) => _MemberCard(
                      entry: e,
                      onNavigate: e.location != null
                          ? () => _navigateToMember(e.location!)
                          : null,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

// ── Data class ────────────────────────────────────────────────────────────────
class _MemberEntry {
  final AppUser user;
  final MemberLocation? location; // null = joined but no GPS yet

  const _MemberEntry({required this.user, this.location});
}

// ── Member card ───────────────────────────────────────────────────────────────
class _MemberCard extends StatelessWidget {
  final _MemberEntry entry;
  final VoidCallback? onNavigate;

  const _MemberCard({required this.entry, this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final loc = entry.location;
    final hasGps = loc != null;
    final isSOS = loc?.isSOS ?? false;
    final isGuide = entry.user.role == UserRole.guide;
    final battery = loc?.battery ?? -1;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isSOS ? AppColors.danger.withOpacity(0.06) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSOS
              ? AppColors.danger
              : hasGps
              ? AppColors.success.withOpacity(0.4)
              : AppColors.border,
          width: isSOS ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 22,
            backgroundColor: isGuide
                ? AppColors.guideSurface
                : AppColors.touristSurface,
            child: Text(
              entry.user.name.isNotEmpty
                  ? entry.user.name[0].toUpperCase()
                  : '?',
              style: GoogleFonts.nunito(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: isGuide
                    ? AppColors.guidePrimary
                    : AppColors.touristPrimary,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.user.name,
                        style: GoogleFonts.nunito(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isSOS)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'SOS',
                          style: GoogleFonts.nunito(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      hasGps ? Icons.gps_fixed : Icons.gps_off,
                      size: 12,
                      color: hasGps
                          ? AppColors.success
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      hasGps ? 'Live GPS' : 'No location yet',
                      style: GoogleFonts.nunito(
                        fontSize: 12,
                        color: hasGps
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (hasGps && battery >= 0) ...[
                      const SizedBox(width: 10),
                      Icon(
                        battery > 20 ? Icons.battery_full : Icons.battery_alert,
                        size: 12,
                        color: battery > 20
                            ? AppColors.textSecondary
                            : AppColors.danger,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        '$battery%',
                        style: GoogleFonts.nunito(
                          fontSize: 12,
                          color: battery > 20
                              ? AppColors.textSecondary
                              : AppColors.danger,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Navigate button
          if (hasGps && onNavigate != null)
            IconButton(
              onPressed: onNavigate,
              icon: const Icon(
                Icons.navigation,
                color: AppColors.guidePrimary,
                size: 22,
              ),
              tooltip: 'Navigate to member',
            ),
        ],
      ),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────────────────────
class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.nunito(
        fontWeight: FontWeight.w800,
        fontSize: 13,
        color: AppColors.textSecondary,
        letterSpacing: 0.5,
      ),
    ),
  );
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, color: color, size: 22),
      const SizedBox(height: 4),
      Text(
        value,
        style: GoogleFonts.nunito(
          fontSize: 22,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
      Text(
        label,
        style: GoogleFonts.nunito(fontSize: 11, color: AppColors.textSecondary),
      ),
    ],
  );
}
