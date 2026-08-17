// lib/screens/guide/guide_alerts_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../utils/app_theme.dart';

class GuideAlertsScreen extends StatelessWidget {
  final String groupId;
  final FirebaseService firebase;

  const GuideAlertsScreen({
    super.key,
    required this.groupId,
    required this.firebase,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts'),
        automaticallyImplyLeading: false,
      ),
      body: StreamBuilder<List<TouristAlert>>(
        stream: firebase.alertsStream(groupId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final alerts = snapshot.data ?? [];
          if (alerts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.notifications_none,
                    size: 56,
                    color: AppColors.border,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No alerts',
                    style: GoogleFonts.nunito(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    'All tourists are safe',
                    style: GoogleFonts.nunito(color: AppColors.textSecondary),
                  ),
                ],
              ),
            );
          }

          // Group by acknowledged
          final active = alerts.where((a) => !a.acknowledged).toList();
          final resolved = alerts.where((a) => a.acknowledged).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (active.isNotEmpty) ...[
                _SectionHeader(
                  label: 'Active (${active.length})',
                  color: AppColors.danger,
                ),
                ...active.map(
                  (a) => _AlertCard(
                    alert: a,
                    onAcknowledge: () =>
                        firebase.acknowledgeAlert(groupId, a.id),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (resolved.isNotEmpty) ...[
                _SectionHeader(
                  label: 'Resolved (${resolved.length})',
                  color: AppColors.textSecondary,
                ),
                ...resolved.map((a) => _AlertCard(alert: a)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  final Color color;
  const _SectionHeader({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.nunito(
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  final TouristAlert alert;
  final VoidCallback? onAcknowledge;

  const _AlertCard({required this.alert, this.onAcknowledge});

  Color get _color {
    switch (alert.type) {
      case AlertType.sos:
        return AppColors.danger;
      case AlertType.separation:
        return AppColors.warning;
      case AlertType.lowBattery:
        return Colors.orange;
      case AlertType.guide:
        return AppColors.guidePrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final time = DateFormat(
      'HH:mm, MMM d',
    ).format(DateTime.fromMillisecondsSinceEpoch(alert.timestamp));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: alert.acknowledged ? AppColors.border : _color,
          width: alert.acknowledged ? 1 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _color.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    alert.typeLabel,
                    style: GoogleFonts.nunito(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _color,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  time,
                  style: GoogleFonts.nunito(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              alert.message,
              style: GoogleFonts.nunito(
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
            if (!alert.acknowledged && onAcknowledge != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: onAcknowledge,
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Acknowledge'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _color,
                      side: BorderSide(color: _color),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      textStyle: GoogleFonts.nunito(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (alert.acknowledged)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      size: 14,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Acknowledged',
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
