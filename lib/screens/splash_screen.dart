// lib/screens/splash_screen.dart
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/models.dart';
import '../services/session_service.dart';
import '../utils/app_theme.dart' as theme;
import 'shared/login_screen.dart';
import 'tourist/tourist_main_screen.dart';
import 'guide/guide_main_screen.dart';
import 'shared/role_selection_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _logoCtrl;
  late final AnimationController _contentCtrl;
  late final AnimationController _pulseCtrl;
  late final AnimationController _bgCtrl;
  late final AnimationController _progressCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;
  late final Animation<double> _pulseSize;
  late final Animation<double> _progress;

  final _session = SessionService();
  String _loadingText = 'Starting up...';

  @override
  void initState() {
    super.initState();
    _setupAnimations();
    _startSequence();
  }

  void _setupAnimations() {
    // Logo bounce in
    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _logoScale = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _logoCtrl, curve: Curves.elasticOut));
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoCtrl,
        curve: const Interval(0.0, 0.5, curve: Curves.easeIn),
      ),
    );

    // Content fade + slide
    _contentCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _contentOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _contentCtrl, curve: Curves.easeOut));
    _contentSlide = Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _contentCtrl, curve: Curves.easeOutCubic),
        );

    // Pulse ring
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _pulseSize = Tween<double>(
      begin: 1.0,
      end: 1.8,
    ).animate(CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeOut));

    // Background particle animation
    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    // Progress bar
    _progressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _progress = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _progressCtrl, curve: Curves.easeInOut));
  }

  Future<void> _startSequence() async {
    // Start progress immediately
    _progressCtrl.forward();

    // small delay then logo bounce in
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    _logoCtrl.forward();

    // Content Slides up
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    _contentCtrl.forward();

    // Pulse starts
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    _pulseCtrl.repeat();

    // Loading text updates
    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _loadingText = 'Connecting to services...');

    await Future.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() => _loadingText = 'Almost there...');

    // Wait for progress bar to complete, then navigate
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    _navigate();
  }

  Future<void> _navigate() async {
    if (!mounted) return;

    try {
      final hasSession = await _session.loadSession();
      if (!mounted) return;

      if (hasSession && _session.currentUser != null) {
        final user = _session.currentUser!;
        final groupId = _session.currentGroupId ?? '';
        final fullUser = AppUser(
          id: user.id,
          name: user.name,
          role: user.role,
          groupId: groupId,
        );
        _goTo(
          user.role == UserRole.guide
              ? GuideMainScreen(user: fullUser)
              : TouristMainScreen(user: fullUser),
        );
        return;
      }

      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser != null) {
        try {
          final snap = await FirebaseDatabase.instance
              .ref('users/${firebaseUser.uid}')
              .get();

          if (snap.exists && mounted) {
            final data = snap.value as Map<dynamic, dynamic>;
            final savedRole = data['role'] as String?;
            final savedName =
                data['name'] as String? ?? firebaseUser.displayName ?? 'User';

            if (savedRole != null) {
              final role = UserRole.values.firstWhere(
                (e) => e.name == savedRole,
                orElse: () => UserRole.tourist,
              );
              final user = AppUser(
                id: firebaseUser.uid,
                name: savedName,
                role: role,
                groupId: '',
              );
              await _session.saveSession(user, '');
              if (!mounted) return;
              _goTo(
                role == UserRole.guide
                    ? GuideMainScreen(user: user)
                    : TouristMainScreen(user: user),
              );
              return;
            }
          }
        } catch (_) {}

        if (!mounted) return;
        // Firebase logged in but no role saved — show role selection
        _goTo(const RoleSelectionScreen());
      } else {
        if (!mounted) return;
        _goTo(const LoginScreen());
      }
    } catch (_) {
      if (!mounted) return;
      _goTo(const LoginScreen());
    }
  }

  void _goTo(Widget screen) {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (ctx, anim, anim2) => screen,
        transitionsBuilder: (ctx, anim, anim2, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  void dispose() {
    _logoCtrl.dispose();
    _contentCtrl.dispose();
    _pulseCtrl.dispose();
    _bgCtrl.dispose();
    _progressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF060D1F),
      body: Stack(
        children: [
          // Animated background
          AnimatedBuilder(
            animation: _bgCtrl,
            builder: (_, __) =>
                CustomPaint(size: size, painter: _BgPainter(_bgCtrl.value)),
          ),

          // ── Main content
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),

                // Logo
                AnimatedBuilder(
                  animation: Listenable.merge([_logoCtrl, _pulseCtrl]),
                  builder: (_, __) => Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Outer pulse ring
                        Opacity(
                          opacity: (1.0 - (_pulseSize.value - 1.0) / 0.8).clamp(
                            0.0,
                            0.25,
                          ),
                          child: Transform.scale(
                            scale: _pulseSize.value,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.AppColors.accent,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Logo
                        Opacity(
                          opacity: _logoOpacity.value.clamp(0.0, 1.0),
                          child: Transform.scale(
                            scale: _logoScale.value.clamp(0.0, 1.2),
                            child: Container(
                              width: 108,
                              height: 108,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF00C9A7),
                                    Color(0xFF1A56DB),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: theme.AppColors.accent.withOpacity(
                                      0.4,
                                    ),
                                    blurRadius: 36,
                                    spreadRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.location_on_rounded,
                                size: 54,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 36),

                // App name + tagline
                FadeTransition(
                  opacity: _contentOpacity,
                  child: SlideTransition(
                    position: _contentSlide,
                    child: Column(
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.white, Color(0xFF00C9A7)],
                          ).createShader(bounds),
                          child: Text(
                            'SmartTour',
                            style: GoogleFonts.nunito(
                              color: Colors.white,
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Smart Tourist Tracking System',
                          style: GoogleFonts.nunito(
                            color: Colors.white.withOpacity(0.6),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 44),

                // Feature pills
                FadeTransition(
                  opacity: _contentOpacity,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: const [
                      _Pill(icon: Icons.gps_fixed_rounded, label: 'Live GPS'),
                      _Pill(icon: Icons.emergency_rounded, label: 'SOS Alert'),
                      _Pill(
                        icon: Icons.chat_bubble_rounded,
                        label: 'Group Chat',
                      ),
                      _Pill(
                        icon: Icons.warning_rounded,
                        label: 'Auto Separation',
                      ),
                    ],
                  ),
                ),

                const Spacer(flex: 2),

                // Progress bar + loading text
                FadeTransition(
                  opacity: _contentOpacity,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 52),
                    child: AnimatedBuilder(
                      animation: _progress,
                      builder: (_, __) => Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: _progress.value,
                              minHeight: 3,
                              backgroundColor: Colors.white.withOpacity(0.07),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF00C9A7),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _loadingText,
                            style: GoogleFonts.nunito(
                              color: Colors.white.withOpacity(0.35),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 32),

                // Version
                Text(
                  'v1.0.0',
                  style: GoogleFonts.nunito(
                    color: Colors.white.withOpacity(0.15),
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Animated background with floating particles
class _BgPainter extends CustomPainter {
  final double t;
  _BgPainter(this.t);

  static final _pts = List.generate(16, (i) {
    final r = math.Random(i * 13 + 7);
    return [
      r.nextDouble(), // x
      r.nextDouble(), // y
      r.nextDouble() * 1.8 + 0.6, // radius
      r.nextDouble() * 0.1 + 0.03, // speed
      r.nextDouble() * math.pi * 2, // phase
    ];
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Deep gradient bg
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF060D1F), Color(0xFF0C1830), Color(0xFF081020)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    // Blue glow top-left
    canvas.drawCircle(
      Offset(size.width * 0.1, size.height * 0.15),
      size.width * 0.5,
      Paint()
        ..color = const Color(0xFF1A56DB).withOpacity(0.1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70),
    );

    // Teal glow bottom-right
    canvas.drawCircle(
      Offset(size.width * 0.9, size.height * 0.8),
      size.width * 0.4,
      Paint()
        ..color = const Color(0xFF00C9A7).withOpacity(0.07)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60),
    );

    // Floating dots
    for (final p in _pts) {
      final angle = t * math.pi * 2 * p[3] + p[4];
      final x = (p[0] + math.sin(angle) * 0.025) * size.width;
      final y = (p[1] + math.cos(angle * 0.7) * 0.035) * size.height;
      canvas.drawCircle(
        Offset(x, y),
        p[2],
        Paint()
          ..color = Colors.white.withOpacity(
            0.1 + math.sin(angle).abs() * 0.05,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BgPainter old) => old.t != t;
}

// Feature pill
class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Pill({required this.icon, required this.label, super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: theme.AppColors.accent, size: 13),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.nunito(
              color: Colors.white.withOpacity(0.7),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
