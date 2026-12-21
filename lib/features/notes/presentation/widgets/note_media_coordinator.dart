import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/app_layout.dart';
import '../../../../core/ui/app_bottom_sheet.dart';
import '../../../../screens/app_lock_screen.dart';

/// Coordinates media insertion (Camera, Gallery) and persistent image storage for notes.
class NoteMediaCoordinator {
  static void showImageOptions({
    required BuildContext context,
    required Future<void> Function(ImageSource source) onPickImage,
    Future<void> Function(ImageSource source)? onScanText,
  }) {
    AppBottomSheet.show(
      context: context,
      title: 'Insert Image',
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.65,
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Gallery'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onPickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Camera'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppLayout.radiusM),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onPickImage(ImageSource.camera);
                },
              ),
              if (onScanText != null) ...[
                const Divider(height: AppLayout.spaceL),
                ListTile(
                  leading: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Scan Text (Camera OCR)'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    onScanText(ImageSource.camera);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.image_search_outlined),
                  title: const Text('Extract Text from Photo'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppLayout.radiusM),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    onScanText(ImageSource.gallery);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static Future<String?> pickAndSaveImage(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final pickedFile = await AppLockScreen.withLockIgnored(
        () => picker.pickImage(source: source),
      );
      if (pickedFile != null) {
        final appDir = await getApplicationDocumentsDirectory();
        final imagesDir = Directory(p.join(appDir.path, 'note_images'));
        if (!await imagesDir.exists()) {
          await imagesDir.create(recursive: true);
        }
        final ext = p.extension(pickedFile.path);
        final uniqueName = '${const Uuid().v4()}$ext';
        final savedFile = await File(pickedFile.path).copy(p.join(imagesDir.path, uniqueName));
        return savedFile.path;
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
    return null;
  }
}
