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
        if (kIsWeb || file.path.startsWith('content://')) {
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

  /// Detects MIME type and canonical file extension from image magic bytes or path.
  static ({String extension, String contentType}) _detectImageType(
    Uint8List bytes,
    String filePath,
  ) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (extension: '.png', contentType: 'image/png');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (extension: '.jpg', contentType: 'image/jpeg');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (extension: '.webp', contentType: 'image/webp');
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return (extension: '.gif', contentType: 'image/gif');
    }

    final lower = filePath.toLowerCase();
    if (lower.endsWith('.png')) {
      return (extension: '.png', contentType: 'image/png');
    }
    if (lower.endsWith('.webp')) {
      return (extension: '.webp', contentType: 'image/webp');
    }
    if (lower.endsWith('.gif')) {
      return (extension: '.gif', contentType: 'image/gif');
    }
    return (extension: '.jpg', contentType: 'image/jpeg');
  }

  static const privatePhotoBuckets = {
    'verification-docs', 'receipts', 'disputes', 'chat-attachments',
  };

  // Old records contain public URLs. Only accept URLs from our Storage origin.
  static ({String bucket, String path})? privatePhotoReference(
    String reference, {String? storageUrl}
  ) {
    final uri = Uri.tryParse(reference);
    if (uri == null) return null;
    var parts = uri.pathSegments;
    if (uri.hasScheme) {
      final endpoint = Uri.tryParse(storageUrl ?? '');
      if (endpoint == null || !endpoint.hasAuthority || !uri.hasAuthority ||
          uri.origin != endpoint.origin ||
          parts.length < 6 ||
          parts.take(4).join('/') != 'storage/v1/object/public') {
        return null;
      }
      parts = parts.skip(4).toList();
    } else if (uri.hasAuthority || reference.startsWith('/')) {
      return null;
    }
    if (parts.length < 2 || !privatePhotoBuckets.contains(parts.first) ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..' ||
            part.contains('/') || part.contains(String.fromCharCode(92)))) {
      return null;
    }
    return (bucket: parts.first, path: parts.skip(1).join('/'));
  }

  static SupabaseClient? get _storageClient {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  static bool isPrivatePhoto(String reference) => privatePhotoReference(
      reference, storageUrl: _storageClient?.storage.url) != null;

  /// Resolves an attachment for display. Store the object reference in the database.
  static Future<String?> resolvePrivatePhoto(String reference) async {
    final client = _storageClient;
    if (client == null || client.auth.currentSession == null) return null;
    final object = privatePhotoReference(reference, storageUrl: client.storage.url);
    if (object == null) return null;
    try {
      return await client.storage.from(object.bucket).createSignedUrl(object.path, 60);
    } catch (_) {
      return null;
    }
  }

  /// Uploads a photo to a Supabase Storage bucket using raw bytes (or File fallback on native).
  /// Returns a Storage reference for private photos, a public URL for avatars, or '' when [strictRemote] is true and upload fails.
  static Future<String> uploadPhotoToStorage({
    required String filePath,
    required String bucket,
    Uint8List? bytes,
    bool strictRemote = false,
    SupabaseClient? customClient,
  }) async {
    final client = customClient ?? _storageClient;
    if (client == null) return filePath;

    final isPrivate = privatePhotoBuckets.contains(bucket);
    final userId = client.auth.currentSession?.user.id;
    if (isPrivate && userId == null) return '';

    try {
      Uint8List? payload = bytes;
      if (payload == null && !kIsWeb) {
        final file = File(filePath);
        if (!await file.exists()) {
          debugPrint('Local photo file does not exist.');
          return (strictRemote || isPrivate) ? '' : filePath;
        }
        payload = await file.readAsBytes();
      }
      if (payload == null || payload.isEmpty) {
        debugPrint('Photo bytes unavailable.');
        return (strictRemote || isPrivate) ? '' : filePath;
      }

      final detected = _detectImageType(payload, filePath);
      final fileName = '${DateTime.now().microsecondsSinceEpoch}${detected.extension}';
      final objectPath = isPrivate ? '$userId/$fileName' : fileName;
      await client.storage.from(bucket).uploadBinary(
            objectPath,
            payload,
            fileOptions: FileOptions(
              upsert: !isPrivate,
              contentType: detected.contentType,
            ),
          );

      if (isPrivate) return '$bucket/$objectPath';
      return client.storage.from(bucket).getPublicUrl(objectPath);
    } catch (e) {
      debugPrint('Photo upload failed for $bucket.');
      return (strictRemote || isPrivate) ? '' : filePath;
    }
  }
}

/// Convenience alias for HardwareInteroperability
typedef HardwareInteroperabilityService = HardwareInteroperability;
