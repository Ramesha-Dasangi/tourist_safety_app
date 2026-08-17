// lib/screens/tourist/tourist_join_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../utils/app_theme.dart';

class TouristJoinScreen extends StatefulWidget {
  final AppUser user;
  final Function(String groupId) onGroupJoined;

  const TouristJoinScreen({
    super.key,
    required this.user,
    required this.onGroupJoined,
  });

  @override
  State<TouristJoinScreen> createState() => _TouristJoinScreenState();
}

class _TouristJoinScreenState extends State<TouristJoinScreen> {
  final _codeController = TextEditingController();
  final _firebase = FirebaseService();
  bool _loading = false;
  String? _error;

  void _joinGroup() async {
    final code = _codeController.text.trim().toUpperCase();
    if (code.length < 6) {
      setState(() => _error = 'Enter the 8-character group code from your guide');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final user = AppUser(
        id: widget.user.id,
        name: widget.user.name,
        role: widget.user.role,
        groupId: code,
      );

      final joined = await _firebase.joinGroup(code, user);
      if (!mounted) return;

      setState(() => _loading = false);

      if (joined) {
        widget.onGroupJoined(code);
      } else {
        setState(() => _error = 'Group not found. Check the code and try again.');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Error joining group. Please check your connection and try again.';
      });
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Hi, ${widget.user.name}!'),
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.touristSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline,
                      color: AppColors.touristPrimary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ask your tour guide for the group code to join.',
                      style: GoogleFonts.nunito(
                        fontSize: 14,
                        color: AppColors.touristPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 40),
            Text(
              'Enter group code',
              style: GoogleFonts.nunito(
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 8,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'XXXXXXXX',
                hintStyle: GoogleFonts.nunito(
                  fontSize: 28,
                  letterSpacing: 8,
                  color: AppColors.border,
                ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: AppColors.touristPrimary, width: 2),
                ),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.touristPrimary,
                ),
                onPressed: _loading ? null : _joinGroup,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Join Group'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
