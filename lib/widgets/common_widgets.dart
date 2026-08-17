// lib/widgets/common_widgets.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/models.dart';
import '../utils/app_theme.dart';

// ─── Alert Banner ─────────────────────────────────────────────────────────────

class AlertBanner extends StatelessWidget {
  final TouristAlert alert;
  final VoidCallback? onAcknowledge;
  final bool showAcknowledge;

  const AlertBanner({
    super.key,
    required this.alert,
    this.onAcknowledge,
    this.showAcknowledge = false,
  });

  Color get _bgColor {
    switch (alert.type) {
      case AlertType.sos:
        return AppColors.danger.withOpacity(0.1);
      case AlertType.separation:
        return AppColors.warning.withOpacity(0.1);
      case AlertType.lowBattery:
        return Colors.orange.withOpacity(0.1);
      case AlertType.guide:
        return AppColors.primary.withOpacity(0.1);
    }
  }

  Color get _borderColor {
    switch (alert.type) {
      case AlertType.sos:
        return AppColors.danger;
      case AlertType.separation:
        return AppColors.warning;
      case AlertType.lowBattery:
        return Colors.orange;
      case AlertType.guide:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: _bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Text(
              alert.typeLabel.substring(0, 2),
              style: const TextStyle(fontSize: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.typeLabel.substring(3),
                    style: GoogleFonts.nunito(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: _borderColor,
                    ),
                  ),
                  Text(
                    alert.message,
                    style: GoogleFonts.nunito(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (showAcknowledge && !alert.acknowledged && onAcknowledge != null)
              TextButton(
                onPressed: onAcknowledge,
                child: Text(
                  'ACK',
                  style: GoogleFonts.nunito(
                    color: _borderColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            if (alert.acknowledged)
              Icon(Icons.check_circle, color: AppColors.success, size: 18),
          ],
        ),
      ),
    );
  }
}

// ─── Member Status Card ───────────────────────────────────────────────────────

class MemberStatusCard extends StatelessWidget {
  final MemberLocation location;
  final VoidCallback? onNavigate;

  const MemberStatusCard({super.key, required this.location, this.onNavigate});

  @override
  Widget build(BuildContext context) {
    final isOnline =
        DateTime.now().millisecondsSinceEpoch - location.timestamp < 30000;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: location.isSOS
              ? AppColors.danger
              : isOnline
              ? AppColors.border
              : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          // Avatar
          CircleAvatar(
            radius: 20,
            backgroundColor: location.isSOS
                ? AppColors.danger
                : location.role == UserRole.guide
                ? AppColors.guidePrimary
                : AppColors.touristPrimary,
            child: Text(
              location.name.isNotEmpty ? location.name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      location.name,
                      style: GoogleFonts.nunito(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (location.isSOS)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'SOS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: isOnline ? AppColors.success : Colors.grey,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isOnline ? 'Online' : 'Offline',
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.battery_std,
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                    Text(
                      ' ${location.battery}%',
                      style: GoogleFonts.nunito(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onNavigate != null)
            IconButton(
              onPressed: onNavigate,
              icon: const Icon(Icons.navigation, color: AppColors.primary),
              tooltip: 'Navigate to member',
            ),
        ],
      ),
    );
  }
}

// ─── SOS Pulse Button ─────────────────────────────────────────────────────────

class SOSButton extends StatefulWidget {
  final VoidCallback onPressed;
  const SOSButton({super.key, required this.onPressed});

  @override
  State<SOSButton> createState() => _SOSButtonState();
}

class _SOSButtonState extends State<SOSButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _scale = Tween<double>(
      begin: 1.0,
      end: 1.08,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onLongPress: widget.onPressed,
        child: Container(
          width: 110,
          height: 110,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.danger,
            boxShadow: [
              BoxShadow(
                color: AppColors.danger.withOpacity(0.4),
                blurRadius: 24,
                spreadRadius: 8,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.emergency, color: Colors.white, size: 36),
              const SizedBox(height: 4),
              Text(
                'SOS',
                style: GoogleFonts.nunito(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Status Chip ──────────────────────────────────────────────────────────────

class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: GoogleFonts.nunito(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
