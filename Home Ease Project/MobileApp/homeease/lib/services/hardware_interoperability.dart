import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

/// Helper service for native mobile hardware integrations:
/// - Phone dialer (url_launcher)
/// - Camera & Gallery image picking (image_picker)
/// - Hybrid local-first Supabase Storage uploads with offline resilience
class HardwareInteroperability {
  /// Strips formatting characters from phone string, keeping digits and leading '+'
  static String cleanPhoneNumber(String rawPhone) {
    final trimmed = rawPhone.trim();
    if (trimmed.isEmpty) return '';
    final hasLeadingPlus = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    return hasLeadingPlus ? '+$digitsOnly' : digitsOnly;
  }

  /// Launches the native phone dialer with the cleaned phone number.
  /// Supports [customLauncher] for dependency injection and deterministic unit testing.
  static Future<bool> dialPhone(
    String rawPhone, {
    Future<bool> Function(Uri uri)? customLauncher,
  }) async {
    final clean = cleanPhoneNumber(rawPhone);
    if (clean.isEmpty) {
      debugPrint('dialPhone called with empty phone number');
      return false;
    }

    final uri = Uri.parse('tel:$clean');

    if (customLauncher != null) {
      return customLauncher(uri);
    }

    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri);
      } else {
        debugPrint('Cannot launch dialer URL: $uri');
      }
    } catch (e) {
      debugPrint('HardwareInteroperability.dialPhone error: $e');
    }
    return false;
  }

  /// Selects an image and returns its path and optional bytes (cross-platform Mobile + Web).
  static Future<({String path, Uint8List? bytes})?> pickImageWithBytes({
    required ImageSource source,
    ImagePicker? customPicker,
  }) async {
    try {
      final picker = customPicker ?? ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (file == null) return null;
      Uint8List? bytes;
      try {
        if (kIsWeb) {
          bytes = await file.readAsBytes();
        } else {
          final ioFile = File(file.path);
          if (ioFile.existsSync()) {
            bytes = ioFile.readAsBytesSync();
          }
        }
      } catch (_) {
        bytes = null;
      }
      return (path: file.path, bytes: bytes);
    } catch (e) {
      debugPrint('HardwareInteroperability.pickImageWithBytes error: $e');
      return null;
    }
  }

  /// Selects an image using native camera or gallery.
  /// Returns the local file path, or null if cancelled.
  static Future<String?> pickImage({
    required ImageSource source,
    ImagePicker? customPicker,
  }) async {
    try {
      final picker = customPicker ?? ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      return file?.path;
    } catch (e) {
      debugPrint('HardwareInteroperability.pickImage error: $e');
      return null;
    }
  }

  /// Selects an image from device photo gallery.
  static Future<String?> pickImageFromGallery({ImagePicker? customPicker}) =>
      pickImage(source: ImageSource.gallery, customPicker: customPicker);

  /// Captures an image using device camera.
  static Future<String?> pickImageFromCamera({ImagePicker? customPicker}) =>
      pickImage(source: ImageSource.camera, customPicker: customPicker);

  /// Uploads a photo to a Supabase Storage bucket using raw bytes (or File fallback on native).
  /// Returns the public HTTPS URL on success, or '' when [strictRemote] is true and upload fails.
  static Future<String> uploadPhotoToStorage({
    required String filePath,
    required String bucket,
    Uint8List? bytes,
    bool strictRemote = false,
    SupabaseClient? customClient,
  }) async {
    SupabaseClient? client = customClient;
    if (client == null) {
      try {
        client = Supabase.instance.client;
      } catch (_) {
        client = null;
      }
    }

    if (client == null) {
      debugPrint('Supabase client unavailable.');
      return filePath;
    }

    try {
      Uint8List? payload = bytes;
      if (payload == null && !kIsWeb) {
        final file = File(filePath);
        if (!await file.exists()) {
          debugPrint('Local file does not exist at $filePath');
          return strictRemote ? '' : filePath;
        }
        payload = await file.readAsBytes();
      }
      if (payload == null || payload.isEmpty) {
        debugPrint('Image bytes unavailable for $filePath');
        return strictRemote ? '' : filePath;
      }

      final rawName = Uri.tryParse(filePath)?.pathSegments.lastOrNull ?? 'upload.jpg';
      final safeName = rawName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_$safeName';

      await client.storage.from(bucket).uploadBinary(
            fileName,
            payload,
            fileOptions: const FileOptions(upsert: true),
          );

      final publicUrl = client.storage.from(bucket).getPublicUrl(fileName);
      debugPrint('Uploaded to Supabase Storage: $publicUrl');
      return publicUrl.isNotEmpty ? publicUrl : (strictRemote ? '' : '$bucket/$fileName');
    } catch (e) {
      debugPrint('HardwareInteroperability.uploadPhotoToStorage error: $e');
      return strictRemote ? '' : filePath;
    }
  }
}

/// Convenience alias for HardwareInteroperability
typedef HardwareInteroperabilityService = HardwareInteroperability;
