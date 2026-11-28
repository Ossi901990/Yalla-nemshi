// lib/screens/edit_profile_screen.dart
import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/user_profile.dart';
import '../services/crash_service.dart';
import '../services/firestore_user_service.dart';
import '../services/profile_storage.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';

class EditProfileScreen extends StatefulWidget {
  final UserProfile? profile;

  const EditProfileScreen({super.key, this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _ageController;
  late TextEditingController _bioController;
  String _gender = 'Not set';
  final _picker = ImagePicker();

  String? _localImagePath; // for mobile/desktop
  String? _imageBase64ForWeb; // for web testing

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameController = TextEditingController(text: p?.name ?? '');
    _ageController = TextEditingController(
      text: (p != null && p.age > 0) ? p.age.toString() : '',
    );
    _bioController = TextEditingController(text: p?.bio ?? '');
    _gender = p?.gender ?? 'Not set';
    // Keep existing image (mobile path OR web base64)
    _localImagePath = p?.profileImagePath;
    _imageBase64ForWeb = p?.profileImageBase64;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );

    if (picked == null) return;

    if (kIsWeb) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _imageBase64ForWeb = base64Encode(bytes);
        _localImagePath = null;
      });
    } else {
      setState(() {
        _localImagePath = picked.path;
        _imageBase64ForWeb = null;
      });
    }
  }

  void _removeImage() {
    setState(() {
      _localImagePath = null;
      _imageBase64ForWeb = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final age = int.tryParse(_ageController.text.trim()) ?? 0;
    final existing = widget.profile;

    final updatedProfile = UserProfile(
      name: _nameController.text.trim(),
      age: age,
      gender: _gender,
      bio: _bioController.text.trim(),

      // Mobile keeps file path
      profileImagePath: kIsWeb
          ? null
          : (_localImagePath ?? existing?.profileImagePath),

      // Web testing uses base64
      profileImageBase64: kIsWeb
          ? (_imageBase64ForWeb ?? existing?.profileImageBase64)
          : null,
    );

    await ProfileStorage.saveProfile(updatedProfile);

    // Publish the change so other users (friends, walk participants) see it.
    // Auth's displayName is what joins/chat read, and FirestoreSyncService
    // copies it over the Firestore name on startup, so update both.
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final name = updatedProfile.name;
        if (name.isNotEmpty && name != user.displayName) {
          await user.updateDisplayName(name);
        }
        await FirestoreUserService.updateUser(
          uid: user.uid,
          displayName: name.isNotEmpty ? name : null,
          bio: updatedProfile.bio,
          age: age > 0 ? age : null,
          gender: _gender != 'Not set' ? _gender : null,
        );
      } catch (e, st) {
        CrashService.recordError(e, st, reason: 'EditProfileScreen._save');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Saved on this device, but could not sync your profile.',
              ),
            ),
          );
        }
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final hasPhoto =
        (_imageBase64ForWeb ?? '').isNotEmpty ||
        (_localImagePath ?? '').isNotEmpty;

    return AppPage(
      title: 'Edit profile',
      bottomBar: Container(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.md,
          AppSpace.page,
          AppSpace.md,
        ),
        decoration: BoxDecoration(
          color: p.background,
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: PillButton(
          label: 'Save',
          expand: true,
          dark: false,
          onPressed: _save,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            AppSpace.xxl,
          ),
          children: [
            // ---- Photo
            AppCard(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppPalette.lime, width: 4),
                    ),
                    child: _ProfilePhotoPreview(
                      imageBase64: _imageBase64ForWeb,
                      hasLocalPhoto: (_localImagePath ?? '').isNotEmpty,
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 18,
                        ),
                        label: Text(hasPhoto ? 'Change photo' : 'Add photo'),
                      ),
                      if (hasPhoto)
                        TextButton.icon(
                          onPressed: _removeImage,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Remove'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.xl),

            // ---- Details
            const SectionHeader(title: 'About you'),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              style: AppText.body(16, color: p.text, weight: FontWeight.w600),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your name';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _ageController,
              decoration: const InputDecoration(labelText: 'Age'),
              style: AppText.body(16, color: p.text, weight: FontWeight.w600),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: AppSpace.md),
            TextFormField(
              controller: _bioController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Bio',
                hintText: 'A line or two about you and how you like to walk',
                alignLabelWithHint: true,
              ),
              style: AppText.body(16, color: p.text, weight: FontWeight.w600),
              minLines: 3,
              maxLines: 5,
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              'Gender',
              style: AppText.body(15, color: p.text, weight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpace.sm),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final (value, label) in const [
                  ('Female', 'Female'),
                  ('Male', 'Male'),
                  ('Not set', 'Prefer not to say'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _gender == value,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _gender = value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'Used for women-only and men-only walks.',
              style: AppText.body(13, color: p.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfilePhotoPreview extends StatelessWidget {
  const _ProfilePhotoPreview({
    required this.imageBase64,
    required this.hasLocalPhoto,
  });

  final String? imageBase64;
  final bool hasLocalPhoto;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    if (kIsWeb && imageBase64 != null && imageBase64!.isNotEmpty) {
      return CircleAvatar(
        radius: 48,
        backgroundColor: p.surfaceMuted,
        backgroundImage: MemoryImage(base64Decode(imageBase64!)),
      );
    }
    // Phones keep a file path; the profile screen shows the actual photo.
    return CircleAvatar(
      radius: 48,
      backgroundColor: hasLocalPhoto ? AppPalette.lime : p.surfaceMuted,
      child: Icon(
        hasLocalPhoto ? Icons.check_rounded : Icons.person_rounded,
        size: 44,
        color: hasLocalPhoto ? AppPalette.ink : p.textMuted,
      ),
    );
  }
}
