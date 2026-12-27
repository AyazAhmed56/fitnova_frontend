import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'web_camera_stub.dart'
    if (dart.library.js_interop) 'web_camera_web.dart';

/// Profile photo kept in the private `profile-photos` storage bucket at
/// `<user id>/avatar.jpg` (see supabase/migrations/002_profile_photos.sql).
/// No profile column is needed, so a missing migration cannot break profiles.
class ProfilePhoto {
  static const bucket = 'profile-photos';
  static final ValueNotifier<int> version = ValueNotifier(0);

  static SupabaseClient get _db => Supabase.instance.client;

  static String? get _path {
    final uid = _db.auth.currentUser?.id;
    return uid == null ? null : '$uid/avatar.jpg';
  }

  /// Short-lived link to the current photo, or null when there is none.
  static Future<String?> url() async {
    final path = _path;
    if (path == null) return null;
    try {
      return await _db.storage.from(bucket).createSignedUrl(path, 3600);
    } catch (e) {
      debugPrint('Profile photo url: $e');
      return null;
    }
  }

  /// Asks gallery or camera, then uploads. Returns true when saved.
  static Future<bool> chooseAndUpload(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !context.mounted) return false;
    return pickAndUpload(context, source: source);
  }

  /// Lets the user pick a photo and uploads it. Returns true when saved.
  static Future<bool> pickAndUpload(
    BuildContext context, {
    ImageSource source = ImageSource.gallery,
  }) async {
    final path = _path;
    if (path == null) return false;
    final messenger = ScaffoldMessenger.of(context);
    try {
      Uint8List? bytes;
      if (source == ImageSource.camera && hasWebCamera) {
        // Browsers ignore the camera hint on desktop, so use the webcam.
        bytes = await captureFromWebcam(context);
      } else {
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 720,
          maxHeight: 720,
          imageQuality: 82,
        );
        bytes = await file?.readAsBytes();
      }
      if (bytes == null) return false;
      final store = _db.storage.from(bucket);
      const options = FileOptions(contentType: 'image/jpeg');
      try {
        await store.uploadBinary(path, bytes, fileOptions: options);
      } on StorageException catch (e) {
        // The photo already exists: replace it instead of inserting.
        final exists = '${e.statusCode}' == '409' ||
            e.message.toLowerCase().contains('exists');
        if (!exists) rethrow;
        await store.updateBinary(path, bytes, fileOptions: options);
      }
      version.value++;
      return true;
    } catch (e) {
      debugPrint('Profile photo upload: $e');
      final detail = e is StorageException ? e.message : '$e';
      messenger.showSnackBar(
        SnackBar(
          content: Text('Could not save the photo: $detail'),
          duration: const Duration(seconds: 8),
        ),
      );
      return false;
    }
  }

  static Future<void> remove() async {
    final path = _path;
    if (path == null) return;
    try {
      await _db.storage.from(bucket).remove([path]);
      version.value++;
    } catch (e) {
      debugPrint('Profile photo remove: $e');
    }
  }
}

/// Round avatar showing the saved photo, or an icon when there is none.
class ProfileAvatar extends StatefulWidget {
  final double radius;
  final VoidCallback? onTap;
  final bool editBadge;

  const ProfileAvatar({
    super.key,
    this.radius = 40,
    this.onTap,
    this.editBadge = false,
  });

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  String? _url;

  @override
  void initState() {
    super.initState();
    ProfilePhoto.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ProfilePhoto.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final url = await ProfilePhoto.url();
    if (mounted) setState(() => _url = url);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.radius;
    return GestureDetector(
      onTap: widget.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.accent],
              ),
            ),
            child: CircleAvatar(
              radius: r,
              backgroundColor: AppColors.tint,
              backgroundImage: _url == null
                  ? null
                  : NetworkImage('$_url&v=${ProfilePhoto.version.value}'),
              child: _url == null
                  ? Icon(Icons.person_rounded, size: r, color: AppColors.muted)
                  : null,
            ),
          ),
          if (widget.editBadge)
            Positioned(
              right: 0,
              bottom: 0,
              child: CircleAvatar(
                radius: r * 0.3,
                backgroundColor: AppColors.primary,
                child: Icon(
                  Icons.camera_alt_rounded,
                  size: r * 0.32,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
