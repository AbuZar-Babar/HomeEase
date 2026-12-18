import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../theme/home_ease_motion.dart';
import '../widgets/flow_widgets.dart';
import '../widgets/home_ease_widgets.dart';
import '../services/hardware_interoperability.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/animated_scale_button.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.initialRole,
    required this.onCreateAccount,
    required this.onBack,
    required this.onSignIn,
  });

  final String initialRole;
  final Function(String role, Map<String, dynamic> data) onCreateAccount;
  final VoidCallback onBack;
  final VoidCallback onSignIn;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  /// Workers sign up in two steps: 0 = account, 1 = work details.
  int _signupStep = 0;
  bool _signupForward = true;

  late String _selectedRole;
  bool _isLoading = false;
  bool _obscurePassword = true;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passController = TextEditingController();

  // Optional Profile Photo state
  String? _avatarLocalPath;
  Uint8List? _avatarPreviewBytes;

  // Worker specific fields
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _cnicController = TextEditingController();
  final TextEditingController _localityController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  String _selectedCategory = 'Cleaner';
  double? _selectedLatitude;
  double? _selectedLongitude;
  String? _cnicDocumentPath;
  String? _cnicLocalPreviewPath;
  Uint8List? _cnicPreviewBytes;
  bool _isUploadingCnic = false;
  final TextEditingController _payoutTitleController = TextEditingController();
  final TextEditingController _payoutNumberController = TextEditingController();
  String _payoutProvider = 'EasyPaisa';

  final List<String> _serviceCategories = [
    'Cleaner',
    'Cook',
    'Nanny',
    'Caregiver',
    'Maid',
    'Electrician',
    'Plumber',
    'Painter',
  ];

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole.isNotEmpty ? widget.initialRole : 'Household';
    _signupStep = 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passController.dispose();
    _rateController.dispose();
    _experienceController.dispose();
    _cnicController.dispose();
    _localityController.dispose();
    _bioController.dispose();
    _payoutTitleController.dispose();
    _payoutNumberController.dispose();
    super.dispose();
  }

  Future<void> _openLocationMapPicker() async {
    HapticFeedback.selectionClick();
    LatLng picked = LatLng(
      _selectedLatitude ?? 34.1688,
      _selectedLongitude ?? 73.2215,
    );

    final confirmed = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.pin_drop_rounded,
                            color: HomeEaseTheme.brand, size: 22),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Drop Pin on Map',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: HomeEaseTheme.textPrimary,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap anywhere on the map to set your service location (${picked.latitude.toStringAsFixed(4)}, ${picked.longitude.toStringAsFixed(4)})',
                      style: const TextStyle(
                          fontSize: 12.5, color: HomeEaseTheme.muted),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: picked,
                            initialZoom: 13.5,
                            onTap: (_, latLng) {
                              setSheetState(() => picked = latLng);
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.homeease.app',
                              tileBuilder: darkModeTileBuilder,
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: picked,
                                  width: 44,
                                  height: 44,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: HomeEaseTheme.brand,
                                    size: 40,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.of(ctx).pop(picked),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Confirm Pin Location'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: HomeEaseTheme.brand,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != null && mounted) {
      setState(() {
        _selectedLatitude = confirmed.latitude;
        _selectedLongitude = confirmed.longitude;
        if (_localityController.text.trim().isEmpty) {
          _localityController.text =
              'Pin (${confirmed.latitude.toStringAsFixed(4)}, ${confirmed.longitude.toStringAsFixed(4)})';
        }
      });
    }
  }

  String? _normalizeCnic(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 13) return null;
    return '${digits.substring(0, 5)}-${digits.substring(5, 12)}-${digits.substring(12)}';
  }

  Future<void> _pickProfilePhoto(bool fromCamera) async {
    HapticFeedback.selectionClick();
    final picked = await HardwareInteroperability.pickImageWithBytes(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _avatarLocalPath = picked.path;
      _avatarPreviewBytes = picked.bytes;
    });
  }

  void _showProfilePhotoSheet() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Profile Photo',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.mintSoft,
                  child: Icon(Icons.camera_alt_rounded, color: HomeEaseTheme.brand),
                ),
                title: const Text('Take Photo with Camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickProfilePhoto(true);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.mintSoft,
                  child: Icon(Icons.photo_library_rounded, color: HomeEaseTheme.brand),
                ),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickProfilePhoto(false);
                },
              ),
              if (_avatarLocalPath != null || _avatarPreviewBytes != null)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: HomeEaseTheme.statusConflict.withValues(alpha: 0.12),
                    child: const Icon(Icons.delete_outline_rounded, color: HomeEaseTheme.statusConflict),
                  ),
                  title: const Text(
                    'Remove Selected Photo',
                    style: TextStyle(color: HomeEaseTheme.statusConflict, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _avatarLocalPath = null;
                      _avatarPreviewBytes = null;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCnicDocument(bool fromCamera) async {
    HapticFeedback.selectionClick();
    final picked = await HardwareInteroperability.pickImageWithBytes(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    );

    if (picked == null || !mounted) return;

    setState(() {
      _cnicLocalPreviewPath = picked.path;
      _cnicPreviewBytes = picked.bytes;
      _cnicDocumentPath = picked.path;
      _isUploadingCnic = true;
    });

    try {
      final uploaded = await HardwareInteroperability.uploadPhotoToStorage(
        filePath: picked.path,
        bucket: 'verification-docs',
        bytes: picked.bytes,
        strictRemote: true,
      );

      if (!mounted) return;
      setState(() {
        _cnicDocumentPath = uploaded;
        _isUploadingCnic = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Text('CNIC verification document uploaded.'),
            ],
          ),
          backgroundColor: HomeEaseTheme.statusVerified,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cnicDocumentPath = null;
        _cnicLocalPreviewPath = null;
        _cnicPreviewBytes = null;
        _isUploadingCnic = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CNIC upload failed: $e'),
          backgroundColor: HomeEaseTheme.statusConflict,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  void _attachCnicDocument() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: HomeEaseTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Upload NADRA CNIC Photo',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: HomeEaseTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Capture or choose a clear photo of your CNIC for admin verification.',
                style: TextStyle(fontSize: 13, color: HomeEaseTheme.muted),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.primaryLight,
                  child: Icon(Icons.camera_alt_rounded, color: HomeEaseTheme.brand),
                ),
                title: const Text('Take Photo (Camera)', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickCnicDocument(true);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: HomeEaseTheme.primaryLight,
                  child: Icon(Icons.photo_library_rounded, color: HomeEaseTheme.brand),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickCnicDocument(false);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSubmit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passController.text;
    final isWorker = _selectedRole == 'Worker';

    if (isWorker && _isUploadingCnic) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please wait for CNIC photo upload to finish.'),
          backgroundColor: HomeEaseTheme.statusPending,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (name.isEmpty || email.isEmpty || phone.isEmpty || password.isEmpty) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(child: Text('Please fill in all basic account details.')),
            ],
          ),
          backgroundColor: HomeEaseTheme.statusConflict,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (password.length < 6) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
              SizedBox(width: 10),
              Expanded(child: Text('Password must be at least 6 characters.')),
            ],
          ),
          backgroundColor: HomeEaseTheme.statusConflict,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (isWorker) {
      final normalizedCnic = _normalizeCnic(_cnicController.text.trim());
      final hasLocation = _localityController.text.trim().isNotEmpty ||
          (_selectedLatitude != null && _selectedLongitude != null);
      if (_rateController.text.trim().isEmpty ||
          _experienceController.text.trim().isEmpty ||
          !hasLocation ||
          normalizedCnic == null ||
          _cnicDocumentPath == null) {
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Please enter rate, experience, location (or map pin), valid 13-digit CNIC, and upload CNIC photo.',
                  ),
                ),
              ],
            ),
            backgroundColor: HomeEaseTheme.statusConflict,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }
    }

    HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);

    final Map<String, dynamic> data = {
      'name': name,
      'email': email,
      'phone': phone,
      'password': password,
      if (_avatarLocalPath != null && _avatarLocalPath!.isNotEmpty) 'avatarPath': _avatarLocalPath,
      if (_avatarPreviewBytes != null && _avatarPreviewBytes!.isNotEmpty) 'avatarBytes': _avatarPreviewBytes,
    };

    if (isWorker) {
      data['category'] = _selectedCategory;
      data['skills'] = [_selectedCategory];
      data['rate'] = _rateController.text.trim();
      data['experience'] = _experienceController.text.trim();
      data['cnic'] = _normalizeCnic(_cnicController.text.trim());
      if (_localityController.text.trim().isNotEmpty) {
        data['locality'] = _localityController.text.trim();
      } else if (_selectedLatitude != null && _selectedLongitude != null) {
        data['locality'] =
            'Pin (${_selectedLatitude!.toStringAsFixed(4)}, ${_selectedLongitude!.toStringAsFixed(4)})';
      }
      if (_selectedLatitude != null && _selectedLongitude != null) {
        data['latitude'] = _selectedLatitude;
        data['longitude'] = _selectedLongitude;
      }
      data['bio'] = _bioController.text.trim().isNotEmpty
          ? _bioController.text.trim()
          : 'Dedicated service professional';
      data['cnicPath'] = _cnicDocumentPath;
      data['cnicDocUrl'] = _cnicDocumentPath;
      if (_payoutNumberController.text.trim().isNotEmpty) {
        data['payoutProvider'] = _payoutProvider;
        data['payoutAccountTitle'] = _payoutTitleController.text.trim().isNotEmpty
            ? _payoutTitleController.text.trim()
            : name;
        data['payoutAccountNumber'] = _payoutNumberController.text.trim();
      }
    }

    try {
      await Future.value(widget.onCreateAccount(_selectedRole, data));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWorker = _selectedRole == 'Worker';
    final mediaQuery = MediaQuery.of(context);
    final isKeyboardOpen = mediaQuery.viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: HomeEaseTheme.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 500;
            final isSmall = constraints.maxWidth < 360;
            final horizontalPadding = isWide ? 32.0 : (isSmall ? 16.0 : 20.0);

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: isKeyboardOpen ? 12.0 : 24.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Back Button Header
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: IconButton(
                            icon: const Icon(Icons.arrow_back_rounded, size: 22),
                            color: HomeEaseTheme.brand,
                            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                            onPressed: widget.onBack,
                            tooltip: 'Back to Sign In',
                          ),
                        ),
                      ),

                      // Header Hero Section
                      _buildHeaderHero(isWorker, isSmall),
                      const SizedBox(height: 22),

                      // Role Switcher Tabs
                      _buildRoleSelector()
                          .animate()
                          .fadeIn(duration: 400.ms, delay: 100.ms)
                          .slideY(begin: 0.1, end: 0, curve: Curves.easeOutCubic),
                      const SizedBox(height: 18),

                      // Main Sign Up Form Card
                      _buildFormCard(isWorker, isWide)
                          .animate()
                          .fadeIn(duration: 450.ms, delay: 200.ms)
                          .slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic),
                      const SizedBox(height: 20),

                      // Footer "Already have an account? Sign in"
                      _buildFooterAction()
                          .animate()
                          .fadeIn(duration: 400.ms, delay: 300.ms),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeaderHero(bool isWorker, bool isSmall) {
    return Column(
      children: [
        // Brand logo on a white plate so the dark-green wordmark reads on the dark theme.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Image.asset(
            'assets/images/homeease_logo.png',
            height: isSmall ? 36 : 44,
            fit: BoxFit.contain,
          ),
        )
            .animate()
            .scale(duration: 450.ms, curve: Curves.easeOutBack)
            .fadeIn(duration: 350.ms),

        const SizedBox(height: 14),

        Text(
          'Create Your Account',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: isSmall ? 23 : 26,
            fontWeight: FontWeight.w800,
            color: HomeEaseTheme.text,
            letterSpacing: -0.5,
          ),
        )
            .animate()
            .fadeIn(duration: 400.ms, delay: 80.ms)
            .slideY(begin: -0.1, end: 0),

        const SizedBox(height: 6),

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Text(
            isWorker
                ? 'Join as a service professional & find jobs nearby'
                : 'Join as a household & hire trusted local helpers',
            key: ValueKey(isWorker),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: isSmall ? 12.5 : 13.5,
              fontWeight: FontWeight.w500,
              color: HomeEaseTheme.muted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRoleSelector() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: HomeEaseTheme.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildRoleTabItem(
              title: 'Household',
              subtitle: 'Request services',
              icon: Icons.home_rounded,
              isSelected: _selectedRole == 'Household',
              onTap: () {
                if (_selectedRole != 'Household') {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedRole = 'Household';
                    _signupStep = 0;
                  });
                }
              },
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _buildRoleTabItem(
              title: 'Worker',
              subtitle: 'Offer services',
              icon: Icons.handyman_rounded,
              isSelected: _selectedRole == 'Worker',
              onTap: () {
                if (_selectedRole != 'Worker') {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedRole = 'Worker';
                    _signupStep = 0;
                  });
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleTabItem({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return AnimatedScaleTap(
      onTap: onTap,
      scaleFactor: 0.96,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? HomeEaseTheme.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          boxShadow: isSelected ? HomeEaseTheme.brandGlow : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? Colors.white : HomeEaseTheme.muted,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.white : HomeEaseTheme.text,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Colors.white.withValues(alpha: 0.8) : HomeEaseTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormCard(bool isWorker, bool isWide) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: HomeEaseTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
        boxShadow: HomeEaseTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Basic Info Header
          Text(
            (isWorker && _signupStep == 1) ? 'Work Details' : 'Basic Information',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: HomeEaseTheme.brand,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 14),

          if (isWorker) ...[
            StepProgress(
              current: _signupStep,
              total: 2,
              labels: const ['Your account', 'Work details'],
            ),
            const SizedBox(height: 18),
          ],
          AnimatedSwitcher(
            duration: HomeEaseMotion.duration(context, const Duration(milliseconds: 300)),
            switchInCurve: HomeEaseTheme.curveEmphasized,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [...previous, if (current != null) current],
            ),
            transitionBuilder: (child, animation) {
              final incoming = child.key == ValueKey('signup-step-${isWorker ? _signupStep : 0}');
              final dx = (_signupForward ? 0.12 : -0.12) * (incoming ? 1 : -1);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: Offset(dx, 0), end: Offset.zero).animate(animation),
                  child: child,
                ),
              );
            },
            child: (isWorker && _signupStep == 1)
                ? KeyedSubtree(key: const ValueKey('signup-step-1'), child: _buildWorkerDetailsSection(isWide))
                : KeyedSubtree(key: const ValueKey('signup-step-0'), child: _buildBasicFields()),
          ),

          const SizedBox(height: 24),

          if (isWorker && _signupStep == 1) ...[
            HomeEaseButton(
              label: 'Back',
              isPrimary: false,
              icon: Icons.arrow_back_rounded,
              onPressed: () => _goSignupStep(0),
            ),
            const SizedBox(height: 10),
          ],

          // Submit CTA Button
          AnimatedScaleTap(
            onTap: _isLoading
                ? null
                : (isWorker && _signupStep == 0)
                    ? _continueToWorkDetails
                    : _handleSubmit,
            scaleFactor: 0.97,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 54,
              width: double.infinity,
              decoration: BoxDecoration(
                color: HomeEaseTheme.coral,
                borderRadius: BorderRadius.circular(18),
                boxShadow: HomeEaseTheme.brandGlow,
              ),
              child: Center(
                child: _isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isWorker
                                ? (_signupStep == 0 ? 'Next: Work details' : 'Register as Worker')
                                : 'Create Household Account',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBasicFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Optional Profile Photo Picker
        Row(
          children: [
            GestureDetector(
              onTap: _showProfilePhotoSheet,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: HomeEaseTheme.mintSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: HomeEaseTheme.brand.withValues(alpha: 0.35), width: 1.5),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: (_avatarPreviewBytes != null && _avatarPreviewBytes!.isNotEmpty)
                        ? Image.memory(_avatarPreviewBytes!, fit: BoxFit.cover)
                        : (!kIsWeb && _avatarLocalPath != null && _avatarLocalPath!.isNotEmpty && File(_avatarLocalPath!).existsSync())
                            ? Image.file(File(_avatarLocalPath!), fit: BoxFit.cover)
                            : const Icon(Icons.person_rounded, color: HomeEaseTheme.brand, size: 30),
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: HomeEaseTheme.brand,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Profile Photo (Optional)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: HomeEaseTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _avatarLocalPath != null
                        ? 'Photo selected — tap to change or remove'
                        : 'Add a clear photo so households & workers recognize you',
                    style: const TextStyle(fontSize: 11.5, color: HomeEaseTheme.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Full Name
        _buildTextField(
          controller: _nameController,
          label: 'Full Name',
          hint: 'e.g. Fatima Ali',
          icon: Icons.person_outline_rounded,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 14),

        // Email
        _buildTextField(
          controller: _emailController,
          label: 'Email Address',
          hint: 'name@example.com',
          icon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 14),

        // Phone Number
        _buildTextField(
          controller: _phoneController,
          label: 'Phone Number',
          hint: '+92 300 1234567',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 14),

        // Password
        _buildPasswordField(),

      ],
    );
  }

  void _goSignupStep(int step) {
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    setState(() {
      _signupForward = step > _signupStep;
      _signupStep = step;
    });
  }

  /// Checks the account fields with the same rules as submit, then moves a
  /// worker on to the work-details step.
  void _continueToWorkDetails() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final password = _passController.text;
    String? problem;
    if (name.isEmpty || email.isEmpty || phone.isEmpty || password.isEmpty) {
      problem = 'Please fill in all basic account details.';
    } else if (password.length < 6) {
      problem = 'Password must be at least 6 characters.';
    }
    if (problem != null) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(problem)),
            ],
          ),
          backgroundColor: HomeEaseTheme.statusConflict,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }
    _goSignupStep(1);
  }

  Widget _buildWorkerDetailsSection(bool isWide) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        Row(
          children: const [
            Icon(Icons.workspace_premium_rounded, size: 18, color: HomeEaseTheme.brand),
            SizedBox(width: 8),
            Text(
              'Professional Profile',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: HomeEaseTheme.brand,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Service Category
        Text(
          'Primary Trade / Service',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HomeEaseTheme.text.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _selectedCategory,
          dropdownColor: HomeEaseTheme.surface,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: HomeEaseTheme.brand),
          style: const TextStyle(fontSize: 14.5, color: HomeEaseTheme.text, fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.handyman_outlined, size: 20, color: HomeEaseTheme.brand),
            filled: true,
            fillColor: HomeEaseTheme.card.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: HomeEaseTheme.brand, width: 2),
            ),
          ),
          items: _serviceCategories.map((cat) {
            return DropdownMenuItem(
              value: cat,
              child: Text(cat),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedCategory = val);
            }
          },
        ),

        const SizedBox(height: 14),

        // Responsive Rate & Experience: side-by-side on wide screens, stacked on small
        if (isWide)
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _rateController,
                  label: 'Expected Rate (PKR)',
                  hint: 'e.g. 2500 / visit',
                  icon: Icons.payments_outlined,
                  action: TextInputAction.next,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildTextField(
                  controller: _experienceController,
                  label: 'Experience',
                  hint: 'e.g. 4 years',
                  icon: Icons.work_history_outlined,
                  action: TextInputAction.next,
                ),
              ),
            ],
          )
        else ...[
          _buildTextField(
            controller: _rateController,
            label: 'Expected Rate (PKR)',
            hint: 'e.g. 2500 / visit',
            icon: Icons.payments_outlined,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _experienceController,
            label: 'Experience',
            hint: 'e.g. 4 years',
            icon: Icons.work_history_outlined,
            action: TextInputAction.next,
          ),
        ],

        const SizedBox(height: 14),

        const SizedBox(height: 14),

        // NADRA CNIC Number
        _buildTextField(
          controller: _cnicController,
          label: 'NADRA CNIC Number',
          hint: 'e.g. 13101-1234567-1',
          icon: Icons.badge_outlined,
          keyboardType: TextInputType.number,
          action: TextInputAction.next,
        ),

        const SizedBox(height: 14),

        // Custom Service Location & Map Pin Picker
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _buildTextField(
                controller: _localityController,
                label: 'Service Location / Area',
                hint: 'e.g. Jinnahabad, Mandian, or custom area',
                icon: Icons.location_on_outlined,
                action: TextInputAction.next,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _openLocationMapPicker,
                icon: Icon(
                  _selectedLatitude != null
                      ? Icons.check_circle_rounded
                      : Icons.map_outlined,
                  size: 18,
                  color: _selectedLatitude != null
                      ? HomeEaseTheme.statusVerified
                      : HomeEaseTheme.brand,
                ),
                label: Text(
                  _selectedLatitude != null ? 'Pinned' : 'Map',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _selectedLatitude != null
                        ? HomeEaseTheme.statusVerified
                        : HomeEaseTheme.brand,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: _selectedLatitude != null
                        ? HomeEaseTheme.statusVerified
                        : HomeEaseTheme.brand,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // Bio
        _buildTextField(
          controller: _bioController,
          label: 'Brief Bio / Description',
          hint: 'Describe your skills, punctuality, and specialties...',
          icon: Icons.notes_rounded,
          maxLines: 2,
          action: TextInputAction.next,
        ),

        const SizedBox(height: 14),

        // Optional Payout Account (so households see real worker transfer info)
        Text(
          'Payout Account (Optional)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HomeEaseTheme.text.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: _payoutProvider,
          dropdownColor: HomeEaseTheme.surface,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.account_balance_wallet_outlined,
                size: 20, color: HomeEaseTheme.brand),
            filled: true,
            fillColor: HomeEaseTheme.card.withValues(alpha: 0.5),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  BorderSide(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            ),
          ),
          items: const ['EasyPaisa', 'JazzCash', 'Bank Transfer']
              .map((p) => DropdownMenuItem(value: p, child: Text(p)))
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _payoutProvider = val);
          },
        ),
        const SizedBox(height: 10),
        _buildTextField(
          controller: _payoutNumberController,
          label: 'Wallet Mobile / IBAN',
          hint: 'e.g. 03001234567 or PK...',
          icon: Icons.numbers_rounded,
          action: TextInputAction.next,
        ),
        const SizedBox(height: 10),
        _buildTextField(
          controller: _payoutTitleController,
          label: 'Account Title',
          hint: 'Account holder full name',
          icon: Icons.account_circle_outlined,
          action: TextInputAction.done,
        ),

        const SizedBox(height: 16),

        // CNIC Document Upload Card
        Text(
          'CNIC / ID Document Verification',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HomeEaseTheme.text.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        AnimatedScaleTap(
          onTap: _attachCnicDocument,
          scaleFactor: 0.98,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            height: 76,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _cnicDocumentPath != null
                  ? HomeEaseTheme.primaryLight.withValues(alpha: 0.5)
                  : HomeEaseTheme.card.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _cnicDocumentPath != null
                    ? HomeEaseTheme.brand
                    : HomeEaseTheme.outline,
                width: _cnicDocumentPath != null ? 1.8 : 1.0,
              ),
            ),
            child: _cnicDocumentPath != null
                ? Row(
                    children: [
                      if (_cnicPreviewBytes != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            _cnicPreviewBytes!,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        )
                      else if (_cnicLocalPreviewPath != null &&
                          !kIsWeb &&
                          File(_cnicLocalPreviewPath!).existsSync())
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(_cnicLocalPreviewPath!),
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: HomeEaseTheme.statusVerified.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: _isUploadingCnic
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.check_circle_rounded, color: HomeEaseTheme.statusVerified, size: 22),
                        ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CNIC Photo Attached',
                              style: TextStyle(
                                color: HomeEaseTheme.brand,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              _cnicDocumentPath!,
                              style: const TextStyle(fontSize: 11, color: HomeEaseTheme.muted),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20, color: HomeEaseTheme.muted),
                        onPressed: () {
                          setState(() {
                            _cnicDocumentPath = null;
                            _cnicLocalPreviewPath = null;
                            _cnicPreviewBytes = null;
                          });
                        },
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: HomeEaseTheme.primaryLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.cloud_upload_outlined, color: HomeEaseTheme.brand, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Upload CNIC / ID Card Copy',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: HomeEaseTheme.text,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Required for verification badge and job eligibility',
                              style: TextStyle(fontSize: 11, color: HomeEaseTheme.muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction action = TextInputAction.next,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HomeEaseTheme.text.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: action,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 14.5, color: HomeEaseTheme.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: HomeEaseTheme.muted, fontSize: 14),
            prefixIcon: Icon(icon, size: 20, color: HomeEaseTheme.brand),
            filled: true,
            fillColor: HomeEaseTheme.card.withValues(alpha: 0.5),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: maxLines > 1 ? 14 : 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: HomeEaseTheme.brand, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Create Password',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: HomeEaseTheme.text.withValues(alpha: 0.85),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontSize: 14.5, color: HomeEaseTheme.text),
          decoration: InputDecoration(
            hintText: 'At least 6 characters',
            hintStyle: const TextStyle(color: HomeEaseTheme.muted, fontSize: 14),
            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20, color: HomeEaseTheme.brand),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                size: 20,
                color: HomeEaseTheme.muted,
              ),
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
            ),
            filled: true,
            fillColor: HomeEaseTheme.card.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: HomeEaseTheme.outline.withValues(alpha: 0.6)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: HomeEaseTheme.brand, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterAction() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      children: [
        const Text(
          'Already have an account?',
          style: TextStyle(
            fontSize: 14,
            color: HomeEaseTheme.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        TextButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            widget.onSignIn();
          },
          style: TextButton.styleFrom(
            foregroundColor: HomeEaseTheme.brand,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          child: const Text(
            'Sign in',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}
