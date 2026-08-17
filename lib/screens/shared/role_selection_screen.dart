// lib/screens/shared/role_selection_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/models.dart';
import '../../services/auth_service.dart';
import '../../services/session_service.dart';
import '../../utils/app_theme.dart' as theme;
import '../tourist/tourist_main_screen.dart';
import '../guide/guide_main_screen.dart';
import 'login_screen.dart';
import 'package:firebase_database/firebase_database.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  final _session = SessionService();
  final _auth = AuthService();
  final _nameController = TextEditingController();
  UserRole? _selectedRole;
  bool _loading = false;
  bool _checkingExisting = true;   // ✅ Check Firebase first

  @override
  void initState() {
    super.initState();
    _checkExistingRole();           // ✅ Auto-skip if role already set
  }

  /// If user already has a saved role in Firebase, skip role selection
  Future<void> _checkExistingRole() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      setState(() => _checkingExisting = false);
      return;
    }

    try {
      final snap = await FirebaseDatabase.instance.ref('users/$uid').get();
      if (!mounted) return;

      if (snap.exists) {
        final data = snap.value as Map<dynamic, dynamic>;
        final savedRole = data['role'] as String?;
        final savedName = data['name'] as String? ??
            _auth.currentUser?.displayName ?? 'User';

        if (savedRole != null) {
          // ✅ Role already saved — auto navigate, skip screen
          final role = UserRole.values.firstWhere(
            (e) => e.name == savedRole,
            orElse: () => UserRole.tourist,
          );
          final user = AppUser(
            id: uid,
            name: savedName,
            role: role,
            groupId: '',
          );
          await _session.saveSession(user, '');
          if (!mounted) return;

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => role == UserRole.guide
                  ? GuideMainScreen(user: user)
                  : TouristMainScreen(user: user),
            ),
          );
          return;
        }

        // Name might be saved even if role is not — pre-fill name
        if (data['name'] != null) {
          _nameController.text = data['name'] as String;
        }
      }
    } catch (_) {}

    if (mounted) setState(() => _checkingExisting = false);
  }

  Future<void> _signOut() async {
    await _auth.signOut();
    await _session.clearSession();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _continue() async {
    if (_nameController.text.trim().isEmpty || _selectedRole == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your name and select a role'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    final uid = _auth.currentUser!.uid;
    final name = _nameController.text.trim();
    final role = _selectedRole!;

    // ✅ Save role + name to Firebase
    await FirebaseDatabase.instance.ref('users/$uid').update({
      'name': name,
      'role': role.name,
      'lastSeen': DateTime.now().millisecondsSinceEpoch,
    });

    final user = AppUser(id: uid, name: name, role: role, groupId: '');
    await SessionService().saveSession(user, '');

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => role == UserRole.guide
            ? GuideMainScreen(user: user)
            : TouristMainScreen(user: user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Show spinner while checking existing role
    if (_checkingExisting) {
      return const Scaffold(
        backgroundColor: theme.AppColors.surface,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: _signOut,
            icon: const Icon(
              Icons.logout,
              size: 16,
              color: theme.AppColors.textSecondary,
            ),
            label: Text(
              'Sign out',
              style: GoogleFonts.nunito(
                color: theme.AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            theme.AppColors.primary,
                            theme.AppColors.accent,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: theme.AppColors.primary.withOpacity(0.25),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'SmartTour',
                      style: GoogleFonts.nunito(
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        color: theme.AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Set up your profile to continue',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        color: theme.AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),

              Text(
                'Your name',
                style: GoogleFonts.nunito(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: theme.AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  hintText: 'Enter your full name',
                  hintStyle:
                      GoogleFonts.nunito(color: theme.AppColors.textSecondary),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: theme.AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: theme.AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: theme.AppColors.primary, width: 2),
                  ),
                  prefixIcon: const Icon(Icons.person_outline,
                      color: theme.AppColors.textSecondary),
                ),
                style: GoogleFonts.nunito(fontSize: 15),
              ),

              const SizedBox(height: 28),

              Text(
                'Select your role',
                style: GoogleFonts.nunito(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: theme.AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _RoleCard(
                      title: 'Tourist',
                      subtitle: 'Join a guided tour',
                      icon: Icons.backpack_rounded,
                      color: theme.AppColors.touristPrimary,
                      selected: _selectedRole == UserRole.tourist,
                      onTap: () =>
                          setState(() => _selectedRole = UserRole.tourist),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _RoleCard(
                      title: 'Guide',
                      subtitle: 'Lead your group',
                      icon: Icons.tour_rounded,
                      color: theme.AppColors.guidePrimary,
                      selected: _selectedRole == UserRole.guide,
                      onTap: () =>
                          setState(() => _selectedRole = UserRole.guide),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _continue,
                  child: _loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Continue'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: selected ? color.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? color : theme.AppColors.border,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  )
                ]
              : [],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: GoogleFonts.nunito(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: selected ? color : theme.AppColors.textPrimary,
              ),
            ),
            Text(
              subtitle,
              style: GoogleFonts.nunito(
                fontSize: 11,
                color: theme.AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
