// lib/screens/guide/guide_create_group_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/models.dart';
import '../../services/firebase_service.dart';
import '../../utils/app_theme.dart';

class GuideCreateGroupScreen extends StatefulWidget {
  final AppUser guide;
  final Function(TourGroup group) onGroupCreated;

  const GuideCreateGroupScreen({
    super.key,
    required this.guide,
    required this.onGroupCreated,
  });

  @override
  State<GuideCreateGroupScreen> createState() => _GuideCreateGroupScreenState();
}

class _GuideCreateGroupScreenState extends State<GuideCreateGroupScreen> {
  final _nameController = TextEditingController();
  final _firebase = FirebaseService();
  bool _loading = false;

  void _createGroup() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a group name')));
      return;
    }

    setState(() => _loading = true);
    final group = await _firebase.createGroup(
      _nameController.text.trim(),
      widget.guide,
    );
    if (!mounted) return;
    setState(() => _loading = false);

    // Show group code dialog
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Group Created!',
          style: GoogleFonts.nunito(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Share this code with your tourists:',
              style: GoogleFonts.nunito(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: group.id));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Code copied!')));
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  color: AppColors.guideSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.guidePrimary),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        group.id,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis, // ✅ prevents overflow
                        style: GoogleFonts.nunito(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                          color: AppColors.guidePrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.copy,
                      color: AppColors.guidePrimary,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.guidePrimary,
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Start Guiding'),
          ),
        ],
      ),
    );

    // Save guidelist in Group
    await _firebase.saveGroupToUser(widget.guide.id, group.id, group.name);

    widget.onGroupCreated(group);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Welcome, ${widget.guide.name}!'),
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
                gradient: LinearGradient(
                  colors: [
                    AppColors.guidePrimary,
                    AppColors.guidePrimary.withBlue(200),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tour, color: Colors.white, size: 32),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Create your tour group',
                          style: GoogleFonts.nunito(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Tourists will use the group code to join',
                          style: GoogleFonts.nunito(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),
            Text(
              'Tour group name',
              style: GoogleFonts.nunito(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                hintText: 'e.g. Colombo Heritage Walk – Group A',
                hintStyle: GoogleFonts.nunito(color: AppColors.textSecondary),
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
                    color: AppColors.guidePrimary,
                    width: 2,
                  ),
                ),
                prefixIcon: const Icon(
                  Icons.tour,
                  color: AppColors.textSecondary,
                ),
              ),
              style: GoogleFonts.nunito(fontSize: 15),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.guidePrimary,
                ),
                onPressed: _loading ? null : _createGroup,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Create Group & Get Code'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
