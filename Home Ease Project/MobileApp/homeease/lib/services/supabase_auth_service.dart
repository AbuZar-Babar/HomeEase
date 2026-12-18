import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/worker_profile.dart';
import 'hardware_interoperability.dart';

/// Production-grade Supabase Authentication Service for HomeEase.
///
/// Supports Household and Worker registration, authentication, role verification
/// against public.profiles, session persistence, and local fallback/demo accounts.
class SupabaseAuthService {
  static final SupabaseAuthService _instance = SupabaseAuthService._internal();
  factory SupabaseAuthService({SupabaseClient? client}) {
    if (client != null) {
      _instance._customClient = client;
    }
    return _instance;
  }

  SupabaseAuthService._internal() {
    _initLocalUsers();
  }

  SupabaseClient? _customClient;
  final List<AppUser> _localUsers = [];
  AppUser? _currentUser;
  String? lastAuthError;

  /// Safe accessor for SupabaseClient. Returns null if uninitialized or offline.
  SupabaseClient? get client {
    if (_customClient != null) return _customClient;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// The currently active AppUser, or null if unauthenticated.
  AppUser? get currentUser => _currentUser;

  /// Indicates if an authenticated user session is currently active.
  bool get isAuthenticated => _currentUser != null;

  /// Current GoTrue session if Supabase is initialized.
  Session? get currentSession => client?.auth.currentSession;

  /// Stream of Supabase Auth state changes.
  Stream<AuthState>? get authStateChanges => client?.auth.onAuthStateChange;

  void _initLocalUsers() {
    _localUsers.clear();
    _localUsers.addAll([
      AppUser(
        id: 'h_demo_1',
        fullName: 'Babar Khan',
        email: 'household@homeease.com',
        phone: '+923001234567',
        password: 'password123',
        role: 'Household',
        accountStatus: 'Active',
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
      ),
      AppUser(
        id: 'worker_1',
        fullName: 'Rabia Bibi',
        email: 'worker@homeease.com',
        phone: '+923111234567',
        password: 'password123',
        role: 'Worker',
        accountStatus: 'Active',
        createdAt: DateTime.now().subtract(const Duration(days: 30)),
      ),
      AppUser(
        id: 'admin_1',
        fullName: 'System Administrator',
        email: 'admin@homeease.com',
        phone: '+923009999999',
        password: 'admin123',
        role: 'Admin',
        accountStatus: 'Active',
        createdAt: DateTime.now().subtract(const Duration(days: 60)),
      ),
    ]);
  }

  /// Resets test state and reloads baseline demo users.
  void resetForTesting() {
    _currentUser = null;
    _initLocalUsers();
  }

  /// Sign up a new user (Household or Worker) with metadata and role persistence.
  Future<AppUser?> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
    Map<String, dynamic>? tradeData,
    String? category,
    String? experience,
    String? rate,
    String? bio,
    String? locality,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    final cleanPhone = phone.trim();
    final cleanRole = role.trim();

    String generatedId = 'u_${DateTime.now().millisecondsSinceEpoch}';
    final rawAvatarInput = tradeData?['avatarUrl']?.toString() ?? tradeData?['avatarPath']?.toString();
    final Uint8List? rawAvatarBytes = tradeData?['avatarBytes'] is Uint8List
        ? tradeData!['avatarBytes'] as Uint8List
        : null;
    String? resolvedAvatarUrl =
        (rawAvatarInput != null && (rawAvatarInput.startsWith('http://') || rawAvatarInput.startsWith('https://')))
            ? rawAvatarInput
            : null;
    final sb = client;

    if (sb != null) {
      lastAuthError = null;
      final isWorkerSignup = cleanRole.toLowerCase() == 'worker';
      final cat = tradeData?['category']?.toString() ?? category ?? 'Cleaner';
      final List<String> skills = (tradeData?['skills'] is List && (tradeData!['skills'] as List).isNotEmpty)
          ? (tradeData['skills'] as List).map((e) => e.toString()).toList()
          : [cat];
      final expRaw = tradeData?['experience']?.toString() ?? experience ?? '1';
      final expYears = int.tryParse(expRaw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
      final rateRaw = tradeData?['rate']?.toString() ?? rate ?? '500';
      final rateMatch = RegExp(r'\d+(?:\.\d+)?').firstMatch(rateRaw);
      final hourlyRate = double.tryParse(rateMatch?.group(0) ?? '') ?? 500.0;
      final bioText = tradeData?['bio']?.toString() ?? bio ?? 'Professional service provider in Abbottabad';
      final locText = tradeData?['locality']?.toString() ?? locality ?? 'Abbottabad';
      final double? latVal = double.tryParse(tradeData?['latitude']?.toString() ?? '');
      final double? lngVal = double.tryParse(tradeData?['longitude']?.toString() ?? '');
      final cnicText = tradeData?['cnic']?.toString();
      String? cnicDocUrl = tradeData?['cnicDocUrl']?.toString() ?? tradeData?['cnicPath']?.toString();
      final payoutProvider = tradeData?['payoutProvider']?.toString();
      final payoutAccountTitle = tradeData?['payoutAccountTitle']?.toString();
      final payoutAccountNumber = tradeData?['payoutAccountNumber']?.toString();

      try {
        final authRes = await sb.auth.signUp(
          email: cleanEmail,
          password: password,
          data: {
            'full_name': cleanName,
            'role': cleanRole.toLowerCase(),
            'phone': cleanPhone,
            if (resolvedAvatarUrl != null && resolvedAvatarUrl.isNotEmpty)
              'avatar_url': resolvedAvatarUrl,
            if (isWorkerSignup) ...{
              'category': cat,
              'skills': skills,
              'experience_years': expYears,
              'hourly_rate': hourlyRate,
              'locality': locText,
              if (latVal != null) 'latitude': latVal,
              if (lngVal != null) 'longitude': lngVal,
              'bio': bioText,
              if (cnicText != null && cnicText.isNotEmpty) 'cnic': cnicText,
              if (cnicDocUrl != null &&
                  cnicDocUrl.isNotEmpty &&
                  (cnicDocUrl.startsWith('http://') || cnicDocUrl.startsWith('https://')))
                'cnic_doc_url': cnicDocUrl,
              if (payoutProvider != null && payoutProvider.isNotEmpty) 'payout_provider': payoutProvider,
              if (payoutAccountTitle != null && payoutAccountTitle.isNotEmpty) 'payout_account_title': payoutAccountTitle,
              if (payoutAccountNumber != null && payoutAccountNumber.isNotEmpty) 'payout_account_number': payoutAccountNumber,
            },
          },
        );

        if (authRes.user == null) {
          lastAuthError = 'Registration did not return a valid Supabase account.';
          return null;
        }
        generatedId = authRes.user!.id;

        if (authRes.session != null) {
          if (resolvedAvatarUrl == null &&
              ((rawAvatarInput != null && rawAvatarInput.trim().isNotEmpty) ||
                  (rawAvatarBytes != null && rawAvatarBytes.isNotEmpty))) {
            try {
              final uploadedAvatar = await HardwareInteroperability.uploadPhotoToStorage(
                filePath: rawAvatarInput ?? 'profile_avatar.jpg',
                bucket: 'profile-photos',
                bytes: rawAvatarBytes,
                strictRemote: true,
                customClient: sb,
              );
              if (uploadedAvatar.isNotEmpty) {
                resolvedAvatarUrl = uploadedAvatar;
              }
            } catch (ae) {
              debugPrint('Supabase avatar upload note: $ae');
            }
          }

          try {
            await sb.from('profiles').upsert({
              'id': generatedId,
              'email': cleanEmail,
              'phone': cleanPhone,
              'full_name': cleanName,
              'role': cleanRole.toLowerCase(),
              if (resolvedAvatarUrl != null && resolvedAvatarUrl.isNotEmpty)
                'avatar_url': resolvedAvatarUrl,
              'created_at': DateTime.now().toIso8601String(),
            });
          } catch (pe) {
            debugPrint('Supabase profiles upsert note: $pe');
          }

          if (resolvedAvatarUrl != null && resolvedAvatarUrl.isNotEmpty) {
            try {
              await sb.from('profile_photos').insert({
                'user_id': generatedId,
                'photo_url': resolvedAvatarUrl,
                'storage_path': _extractStoragePath(resolvedAvatarUrl, 'profile-photos'),
                'is_active': true,
              });
            } catch (ppe) {
              debugPrint('Supabase profile_photos insert note: $ppe');
            }
          }

          if (isWorkerSignup) {
            try {
              if (cnicDocUrl != null &&
                  cnicDocUrl.isNotEmpty &&
                  !cnicDocUrl.startsWith('http://') &&
                  !cnicDocUrl.startsWith('https://')) {
                final uploaded = await HardwareInteroperability.uploadPhotoToStorage(
                  filePath: cnicDocUrl,
                  bucket: 'verification-docs',
                  strictRemote: true,
                );
                if (uploaded.isNotEmpty) cnicDocUrl = uploaded;
              }

              await sb.from('worker_profiles').upsert({
                'id': generatedId,
                'skills': skills,
                'experience_years': expYears,
                'hourly_rate': hourlyRate,
                'locality': locText,
                if (latVal != null) 'latitude': latVal,
                if (lngVal != null) 'longitude': lngVal,
                'bio': bioText,
                'rating': 0.0,
                'verified': false,
                'verification_status': 'PendingVerification',
                if (cnicText != null && cnicText.isNotEmpty) 'cnic': cnicText,
                if (cnicDocUrl != null && cnicDocUrl.isNotEmpty) 'cnic_doc_url': cnicDocUrl,
                if (payoutProvider != null && payoutProvider.isNotEmpty) 'payout_provider': payoutProvider,
                if (payoutAccountTitle != null && payoutAccountTitle.isNotEmpty) 'payout_account_title': payoutAccountTitle,
                if (payoutAccountNumber != null && payoutAccountNumber.isNotEmpty) 'payout_account_number': payoutAccountNumber,
              });
            } catch (we) {
              debugPrint('Supabase worker_profiles population note: $we');
            }
          }
        }
      } on AuthException catch (ae) {
        lastAuthError = ae.message;
        debugPrint('Supabase signUp AuthException: ${ae.message}');
        return null;
      } catch (e) {
        lastAuthError = 'Registration failed: $e';
        debugPrint('Supabase signUp error: $e');
        return null;
      }
    }

    if (sb == null && resolvedAvatarUrl == null && rawAvatarInput != null && rawAvatarInput.trim().isNotEmpty) {
      resolvedAvatarUrl = rawAvatarInput.trim();
    }

    final newUser = AppUser(
      id: generatedId,
      fullName: cleanName,
      email: cleanEmail,
      phone: cleanPhone,
      password: password,
      role: cleanRole,
      accountStatus: 'Active',
      avatarUrl: resolvedAvatarUrl,
      createdAt: DateTime.now(),
    );

    // Cache locally for instant availability and fallback
    _localUsers.removeWhere((u) => u.email.toLowerCase() == cleanEmail);
    _localUsers.add(newUser);
    _currentUser = newUser;

    return newUser;
  }

  /// Sign in with email, password, and expected role.
  /// Validates role against Supabase public.profiles or userMetadata.
  Future<AppUser?> signIn(String email, String password, String role) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanRole = role.trim();

    // Find any matching local fallback user
    final localMatch = _findLocalUser(cleanEmail, password, cleanRole);

    final sb = client;
    lastAuthError = null;
    if (sb != null) {
      try {
        final authRes = await sb.auth.signInWithPassword(
          email: cleanEmail,
          password: password,
        );

        final authUser = authRes.user;
        if (authUser != null) {
          Map<String, dynamic>? profile;
          try {
            profile = await sb
                .from('profiles')
                .select()
                .eq('id', authUser.id)
                .maybeSingle();
          } catch (pe) {
            debugPrint('Profile query note: $pe');
          }

          final dbRole = profile?['role']?.toString().toLowerCase() ??
              authUser.userMetadata?['role']?.toString().toLowerCase();

          if (dbRole != null && dbRole.isNotEmpty && dbRole != cleanRole.toLowerCase()) {
            lastAuthError = 'Account is registered as ${dbRole.toUpperCase()}, not $cleanRole.';
            await sb.auth.signOut();
            return null;
          }

          final appUser = AppUser(
            id: authUser.id,
            fullName: profile?['full_name']?.toString() ??
                authUser.userMetadata?['full_name']?.toString() ??
                cleanEmail.split('@').first,
            email: authUser.email ?? cleanEmail,
            phone: profile?['phone']?.toString() ??
                authUser.userMetadata?['phone']?.toString() ??
                '',
            password: password,
            role: cleanRole,
            accountStatus: 'Active',
            avatarUrl: profile?['avatar_url']?.toString() ??
                authUser.userMetadata?['avatar_url']?.toString(),
            createdAt: profile?['created_at'] != null
                ? DateTime.tryParse(profile!['created_at']) ?? DateTime.now()
                : DateTime.now(),
          );

          _currentUser = appUser;
          return appUser;
        }
      } on AuthException catch (ae) {
        lastAuthError = ae.message;
        debugPrint('Supabase AuthException: ${ae.message}');
        return null;
      } catch (e) {
        lastAuthError = 'Sign in failed: $e';
        debugPrint('Supabase signIn general error: $e');
        return null;
      }
      return null;
    }

    // Supabase client unavailable (e.g. offline unit tests only)
    if (localMatch != null) {
      _currentUser = localMatch;
      return localMatch;
    }

    return null;
  }

  /// Sign out current user and clear Supabase session.
  Future<void> signOut() async {
    _currentUser = null;
    final sb = client;
    if (sb != null) {
      try {
        await sb.auth.signOut();
      } catch (e) {
        debugPrint('Supabase signOut note: $e');
      }
    }
  }

  /// Restores active session on app launch if available.
  Future<AppUser?> restoreSession() async {
    final sb = client;
    if (sb != null && sb.auth.currentSession != null) {
      final user = sb.auth.currentUser;
      if (user != null) {
        try {
          final profile = await sb
              .from('profiles')
              .select()
              .eq('id', user.id)
              .maybeSingle();

          final role = profile?['role']?.toString() ??
              user.userMetadata?['role']?.toString() ??
              'Household';
          final roleLower = role.toLowerCase();
          final String mappedRole = roleLower == 'admin'
              ? 'Admin'
              : (roleLower == 'worker' ? 'Worker' : 'Household');

          final appUser = AppUser(
            id: user.id,
            fullName: profile?['full_name']?.toString() ??
                user.userMetadata?['full_name']?.toString() ??
                user.email?.split('@').first ??
                'User',
            email: user.email ?? '',
            phone: profile?['phone']?.toString() ??
                user.userMetadata?['phone']?.toString() ??
                '',
            password: '',
            role: mappedRole,
            accountStatus: 'Active',
            avatarUrl: profile?['avatar_url']?.toString() ??
                user.userMetadata?['avatar_url']?.toString(),
            createdAt: profile?['created_at'] != null
                ? DateTime.tryParse(profile!['created_at']) ?? DateTime.now()
                : DateTime.now(),
          );
          _currentUser = appUser;
          return appUser;
        } catch (e) {
          debugPrint('Error restoring Supabase session: $e');
        }
      }
    }
    return _currentUser;
  }

  String _extractStoragePath(String url, String bucket) {
    final marker = '/storage/v1/object/public/$bucket/';
    final idx = url.indexOf(marker);
    if (idx != -1) {
      return url.substring(idx + marker.length);
    }
    return Uri.tryParse(url)?.pathSegments.lastOrNull ?? url;
  }

  /// Uploads and persists a new active profile photo in Supabase Storage (`profile-photos`),
  /// `public.profile_photos`, and `public.profiles.avatar_url`.
  Future<String?> updateProfilePhoto({
    required String filePath,
    Uint8List? bytes,
  }) async {
    final user = _currentUser;
    final sb = client;
    final targetUserId = sb?.auth.currentUser?.id ?? user?.id;
    if (targetUserId == null || targetUserId.isEmpty) {
      return null;
    }

    String resolvedUrl = filePath;
    if (sb != null) {
      final uploaded = await HardwareInteroperability.uploadPhotoToStorage(
        filePath: filePath,
        bucket: 'profile-photos',
        bytes: bytes,
        strictRemote: true,
        customClient: sb,
      );
      if (uploaded.isEmpty) {
        throw Exception('Profile photo upload failed. Please try again.');
      }
      resolvedUrl = uploaded;

      await sb.from('profile_photos').insert({
        'user_id': targetUserId,
        'photo_url': resolvedUrl,
        'storage_path': _extractStoragePath(resolvedUrl, 'profile-photos'),
        'is_active': true,
      });

      await sb
          .from('profiles')
          .update({'avatar_url': resolvedUrl})
          .eq('id', targetUserId);
    }

    if (user != null) {
      final updated = user.copyWith(avatarUrl: resolvedUrl);
      _currentUser = updated;
      final localIdx = _localUsers.indexWhere((u) => u.id == user.id || u.email.toLowerCase() == user.email.toLowerCase());
      if (localIdx != -1) {
        _localUsers[localIdx] = updated;
      }
    }

    return resolvedUrl;
  }

  /// Clears the user's active profile photo from `public.profile_photos` and `public.profiles`.
  Future<void> removeProfilePhoto() async {
    final user = _currentUser;
    final sb = client;
    final targetUserId = sb?.auth.currentUser?.id ?? user?.id;
    if (sb != null && targetUserId != null && targetUserId.isNotEmpty) {
      await sb
          .from('profile_photos')
          .update({'is_active': false})
          .eq('user_id', targetUserId)
          .eq('is_active', true);
      await sb
          .from('profiles')
          .update({'avatar_url': null})
          .eq('id', targetUserId);
    }

    if (user != null) {
      final updated = user.copyWith(clearAvatarUrl: true);
      _currentUser = updated;
      final localIdx = _localUsers.indexWhere((u) => u.id == user.id || u.email.toLowerCase() == user.email.toLowerCase());
      if (localIdx != -1) {
        _localUsers[localIdx] = updated;
      }
    }
  }

  /// Get demo accounts for quick auto-fill in UI or evaluation.
  List<AppUser> getDemoAccounts() {
    return _localUsers
        .where((u) => u.id.startsWith('h_demo') || u.id == 'worker_1' || u.id == 'admin_1')
        .toList();
  }

  AppUser? _findLocalUser(String cleanEmail, String password, String cleanRole) {
    try {
      final user = _localUsers.firstWhere(
        (u) =>
            u.email.trim().toLowerCase() == cleanEmail &&
            u.password == password &&
            u.role.toLowerCase() == cleanRole.toLowerCase(),
      );
      return user;
    } catch (_) {
      return null;
    }
  }
}
