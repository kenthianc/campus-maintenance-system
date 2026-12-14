import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'campus_theme.dart';
import 'campuscare_api.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.api,
    required this.initialProfile,
    this.imagePicker,
  });

  final CampusCareApi api;
  final Map<String, dynamic> initialProfile;
  final ImagePicker? imagePicker;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const maxPhotoBytes = 5 * 1024 * 1024;

  late Map<String, dynamic> profile = widget.initialProfile;
  late final picker = widget.imagePicker ?? ImagePicker();
  Uint8List? photo;
  bool loading = false;
  bool updating = false;
  String? loadError;
  String? uploadError;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final current = await widget.api.getProfile();
      if (!mounted) return;
      setState(() => profile = current);
      final image = current['has_profile_photo'] == true
          ? await widget.api.loadProfilePhoto()
          : null;
      if (mounted) setState(() => photo = image);
    } on Exception catch (error) {
      if (mounted) setState(() => loadError = error.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> changePhoto() async {
    if (loading || updating) return;
    setState(() {
      updating = true;
      uploadError = null;
    });
    try {
      final image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (image == null || !mounted) return;
      if (await image.length() > maxPhotoBytes) {
        if (mounted) {
          setState(
            () => uploadError = 'Choose a photo that is 5 MB or smaller.',
          );
        }
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      final saved = await widget.api.saveProfilePhoto(bytes, image.name);
      if (!mounted) return;
      setState(() {
        photo = saved;
        profile = {...profile, 'has_profile_photo': true};
        loadError = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile photo updated.')));
    } on Exception catch (error) {
      if (mounted) setState(() => uploadError = error.toString());
    } finally {
      if (mounted) setState(() => updating = false);
    }
  }

  String field(String key) => (profile[key] as String? ?? '').trim();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final parts = [
      field('first_name'),
      field('last_name'),
    ].where((part) => part.isNotEmpty);
    final username = field('username');
    final displayName = parts.isEmpty ? username : parts.join(' ');
    final initialParts = parts.isEmpty ? [username] : parts;
    final initials = initialParts
        .where((part) => part.isNotEmpty)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    final role = field('role') == 'technician' ? 'Technician' : 'Requester';
    final department = field('department');
    final image = photo;

    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: CampusContent(
        maxWidth: 480,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 52,
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      foregroundImage: image == null
                          ? null
                          : MemoryImage(image),
                      onForegroundImageError: image == null ? null : (_, _) {},
                      child: initials.isEmpty
                          ? const Icon(Icons.person_outline, size: 44)
                          : Text(
                              initials,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: colors.onPrimary,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    if (displayName.isNotEmpty)
                      Semantics(
                        header: true,
                        child: Text(
                          displayName,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                      ),
                    Text(role, style: theme.textTheme.titleMedium),
                    if (department.isNotEmpty)
                      Text(department, textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: loading || updating ? null : changePhoto,
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(
                        profile['has_profile_photo'] == true
                            ? 'Change photo'
                            : 'Add photo',
                      ),
                    ),
                    if (loading || updating) ...[
                      const SizedBox(height: 16),
                      LinearProgressIndicator(
                        semanticsLabel: updating
                            ? 'Updating profile photo'
                            : 'Loading profile',
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (loadError case final message?) ...[
              const SizedBox(height: 16),
              RequestNotice(
                title: 'Could not load profile',
                message: message,
                isError: true,
                action: OutlinedButton(
                  onPressed: loading || updating ? null : loadProfile,
                  child: const Text('Retry'),
                ),
              ),
            ],
            if (uploadError case final message?) ...[
              const SizedBox(height: 16),
              RequestNotice(
                title: 'Could not update photo',
                message: message,
                isError: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
