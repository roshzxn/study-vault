import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:study_vault/core/design/design_system.dart';

/// Centralized utility for managing storage, media, and camera permissions
/// across all Android versions (Android 9 through Android 15+).
class PermissionUtils {
  /// Requests necessary file storage permissions.
  ///
  /// When picking documents via Android SAF (`FilePicker`), broad media
  /// permissions (`photos`, `videos`, `audio`) are not required; set
  /// [includeMedia] to `true` only for callers that specifically browse media.
  static Future<bool> requestFileStoragePermission({
    BuildContext? context,
    bool includeMedia = false,
  }) async {
    if (!Platform.isAndroid) {
      return true;
    }

    try {
      final permissions = <Permission>[
        Permission.storage,
        if (includeMedia) ...[
          Permission.photos,
          Permission.videos,
          Permission.audio,
        ],
      ];
      final statuses = await permissions.request();

      final isAnyGranted = statuses.values.any(
        (status) => status.isGranted || status.isLimited,
      );

      if (isAnyGranted) {
        return true;
      }

      // If legacy storage permission is permanently denied, guide the user
      // when media access was explicitly requested.
      final isPermanentlyDenied = statuses[Permission.storage]?.isPermanentlyDenied == true;

      if (includeMedia && isPermanentlyDenied && context != null && context.mounted) {
        await showPermissionRationaleDialog(
          context: context,
          title: 'Storage Permission Required',
          message:
              'Study Vault requires file management permission to upload, organize, and sync your study materials (PDFs, slides, notes, images) from your device storage.',
          onOpenSettings: () => openAppSettings(),
        );
      }

      // System SAF file picker works on Android 10–15+ without broad storage grants.
      return !includeMedia || isAnyGranted;
    } catch (e) {
      debugPrint('[PermissionUtils] Storage permission request error: $e');
      return true;
    }
  }

  /// Requests camera permission for document scanning and OCR.
  static Future<bool> requestCameraPermission({BuildContext? context}) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return true;
    }

    try {
      final status = await Permission.camera.request();
      if (status.isGranted) {
        return true;
      }

      if (status.isPermanentlyDenied && context != null && context.mounted) {
        await showPermissionRationaleDialog(
          context: context,
          title: 'Camera Permission Required',
          message:
              'Camera access is required to capture and extract text from physical study materials, book pages, and whiteboard diagrams.',
          onOpenSettings: () => openAppSettings(),
        );
      }

      return status.isGranted;
    } catch (e) {
      debugPrint('[PermissionUtils] Camera permission request error: $e');
      return false;
    }
  }

  /// Shows a clean, user-friendly rationale modal explaining why permission is required.
  static Future<void> showPermissionRationaleDialog({
    required BuildContext context,
    required String title,
    required String message,
    required VoidCallback onOpenSettings,
  }) async {
    await AppModal.show<void>(
      context: context,
      title: title,
      message: message,
      icon: Icons.folder_special_rounded,
      cancelText: 'Cancel',
      confirmText: 'Open Settings',
      onConfirm: () {
        Navigator.of(context, rootNavigator: true).pop();
        onOpenSettings();
      },
    );
  }
}
