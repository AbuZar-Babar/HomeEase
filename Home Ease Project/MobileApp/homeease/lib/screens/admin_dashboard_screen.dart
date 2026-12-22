import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/worker_profile.dart';
import '../services/audit_log_service.dart';
import '../services/booking_repository.dart';
import '../services/dispute_repository.dart';
import '../services/localization_service.dart';
import '../services/notification_service.dart';
import '../services/supabase_auth_service.dart';
import '../services/worker_repository.dart';
import '../theme/home_ease_theme.dart';
import 'admin/admin_filter_chip.dart';
import 'admin/analytics_desk.dart';
import 'admin/audit_logs_desk.dart';
import 'admin/disputes_desk.dart';
import 'admin/verification_desk.dart';

/// Milestone 3: Responsive Web & Mobile Admin Governance & Moderation Dashboard.
///
/// Features:
/// - Dual-screen responsiveness: Breakpoint `constraints.maxWidth >= 900dp`
///   * Desktop/Web (>= 900dp): Persistent left sidebar (260dp) + multi-column grid/feed.
///   * Mobile (< 900dp): Top app bar + compact tab selector + single-column feed.
/// - Tab 1: Platform Analytics (Gross PKR volume, total bookings, active disputes, verified workers, category bars).
/// - Tab 2: Worker Verification Desk (NADRA CNIC format, bio, experience, 1-tap Approve/Reject).
/// - Tab 3: Dispute Resolution Desk (live feed, evidence thumbnail, Refund/Payout/Dismiss actions).
/// - Tab 4: System Audit Logs (chronological timeline of platform events).
/// - Strict touch targets >= 48x48dp across all interactive controls.
/// - Full bi-directional English (LTR) and Urdu (RTL) support.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.onLogout,
    this.onLanguageChanged,
  });

  final VoidCallback onLogout;
  final VoidCallback? onLanguageChanged;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedTabIndex =
      0; // 0: Analytics, 1: Verification, 2: Disputes, 3: Audit Logs
  bool _isLoading = true;

  // Data cache
  List<Booking> _allBookings = [];
  List<WorkerProfile> _allWorkers = [];
  List<Dispute> _allDisputes = [];
  Map<String, String> _profileNamesById = {};

  final AuditLogService _auditService = AuditLogService();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final bookingsFuture = BookingRepository().fetchAllBookings();
      final workersFuture = WorkerRepository().fetchAllWorkersAdmin();
      final disputesFuture = DisputeRepository().fetchAllDisputes();
      final auditLogsFuture = _auditService.fetchLiveLogs();

      final results = await Future.wait([
        bookingsFuture,
        workersFuture,
        disputesFuture,
        auditLogsFuture,
      ]);

      final profileNames = <String, String>{};
      try {
        final sb = Supabase.instance.client;
        final profileRows = await sb.from('profiles').select('id, full_name');
        for (final row in profileRows as List<dynamic>) {
          if (row is Map<String, dynamic>) {
            final id = row['id']?.toString() ?? '';
            final name = row['full_name']?.toString() ?? '';
            if (id.isNotEmpty && name.trim().isNotEmpty) {
              profileNames[id] = name.trim();
            }
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() {
          _allBookings = results[0] as List<Booking>;
          _allWorkers = results[1] as List<WorkerProfile>;
          _allDisputes = results[2] as List<Dispute>;
          _profileNamesById = profileNames;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('AdminDashboardScreen._loadAllData error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Badges for sidebar & tabs
  int get _activeDisputesCount {
    return _allDisputes.where((d) => d.status.toLowerCase() == 'open').length;
  }

  int get _pendingWorkersCount {
    return _allWorkers
        .where((w) => w.verificationStatus.toLowerCase().contains('pending'))
        .length;
  }

  // Worker Moderation Actions
  Future<void> _approveWorker(WorkerProfile worker) async {
    HapticFeedback.mediumImpact();
    final updated = await WorkerRepository().updateWorkerVerificationStatus(
      workerId: worker.id,
      status: 'Verified',
      rejectionReason: '',
    );
    if (updated != null) {
      final adminEmail =
          SupabaseAuthService().currentUser?.email ?? 'admin@homeease.com';
      _auditService.logEvent(
        actionType: 'verification',
        title: 'Worker Verification Approved',
        description:
            'Approved ${worker.name} (${worker.role}) with CNIC ${worker.formattedCnic} in ${worker.location}.',
        actor: 'Admin ($adminEmail)',
        severity: 'success',
      );
      await NotificationService().addNotification(
        NotificationModel(
          id: 'notif_verif_${DateTime.now().millisecondsSinceEpoch}',
          userId: worker.id,
          title: 'Worker Account Approved',
          titleUrdu: 'آپ کا ورکر اکاؤنٹ منظور ہو گیا ہے',
          message:
              'Your profile and CNIC have been verified by Admin. You can now receive bookings and apply to jobs.',
          messageUrdu:
              'ایڈمن نے آپ کی پروفائل اور شناختی کارڈ کی تصدیق کر دی ہے۔ اب آپ کام حاصل کر سکتے ہیں۔',
          type: 'Verification',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LocalizationService.isUrdu
                  ? '${worker.name} کی تصدیق منظور کر لی گئی ہے۔'
                  : 'Worker ${worker.name} approved as Verified.',
            ),
            backgroundColor: HomeEaseTheme.statusVerified,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        _loadAllData();
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Failed to update worker verification status in database.'),
          backgroundColor: HomeEaseTheme.statusConflict,
        ),
      );
    }
  }

  Future<void> _rejectWorker(WorkerProfile worker, {String? reason}) async {
    HapticFeedback.heavyImpact();
    final effectiveReason = (reason != null && reason.trim().isNotEmpty)
        ? reason.trim()
        : (worker.rejectionReason?.trim().isNotEmpty == true
            ? worker.rejectionReason!.trim()
            : 'Credential mismatch / incomplete CNIC verification.');
    final updated = await WorkerRepository().updateWorkerVerificationStatus(
      workerId: worker.id,
      status: 'Rejected',
      rejectionReason: effectiveReason,
    );
    if (updated != null) {
      final adminEmail = SupabaseAuthService().currentUser?.email ?? 'Admin';
      _auditService.logEvent(
        actionType: 'verification',
        title: 'Worker Verification Rejected',
        description:
            'Rejected verification for ${worker.name} (${worker.role}): $effectiveReason',
        actor: 'Admin ($adminEmail)',
        severity: 'danger',
      );
      await NotificationService().addNotification(
        NotificationModel(
          id: 'notif_verif_${DateTime.now().millisecondsSinceEpoch}',
          userId: worker.id,
          title: 'Verification Rejected',
          titleUrdu: 'آپ کی تصدیق مسترد کر دی گئی ہے',
          message: 'Reason: $effectiveReason',
          messageUrdu: 'وجہ: $effectiveReason',
          type: 'Verification',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LocalizationService.isUrdu
                  ? '${worker.name} کی تصدیق مسترد کر دی گئی۔'
                  : 'Worker ${worker.name} verification rejected.',
            ),
            backgroundColor: HomeEaseTheme.statusConflict,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        _loadAllData();
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to reject worker in database.'),
          backgroundColor: HomeEaseTheme.statusConflict,
        ),
      );
    }
  }

  // Dispute Adjudication Actions
  Future<void> _adjudicateDispute(
      Dispute dispute, String resolutionStatus, String notes) async {
    HapticFeedback.mediumImpact();
    try {
      final adminUser = SupabaseAuthService().currentUser;
      final adminActor = adminUser?.email ?? 'Admin';
      final shortDisputeId =
          dispute.id.length > 8 ? dispute.id.substring(0, 8) : dispute.id;

      await DisputeRepository().resolveDispute(
        disputeId: dispute.id,
        resolutionStatus: resolutionStatus,
        resolutionNotes: notes,
        adminId: adminUser?.id ?? 'admin_1',
      );

      final String actionTitle = resolutionStatus == 'resolved_refund'
          ? 'Dispute Refund Authorized'
          : (resolutionStatus == 'resolved_payout'
              ? 'Dispute Payout Released'
              : 'Dispute Dismissed');

      final String severity = resolutionStatus == 'resolved_refund'
          ? 'info'
          : (resolutionStatus == 'resolved_payout' ? 'success' : 'warning');

      _auditService.logEvent(
        actionType: 'dispute',
        title: actionTitle,
        description:
            'Dispute #$shortDisputeId adjudicated with status $resolutionStatus: $notes',
        actor: 'Admin ($adminActor)',
        severity: severity,
      );

      for (final targetUserId in {
        dispute.complainantId,
        dispute.respondentId
      }) {
        if (targetUserId.isEmpty) continue;
        await NotificationService().addNotification(
          NotificationModel(
            id: 'notif_disp_${DateTime.now().millisecondsSinceEpoch}_${targetUserId.hashCode.abs()}',
            userId: targetUserId,
            title: actionTitle,
            titleUrdu: resolutionStatus == 'resolved_refund'
                ? 'شکایت برائے واپسی رقم منظور'
                : (resolutionStatus == 'resolved_payout'
                    ? 'شکایت: ورکر کو ادائیگی جاری'
                    : 'شکایت خارج کر دی گئی'),
            message: 'Dispute #$shortDisputeId has been adjudicated: $notes',
            messageUrdu: 'شکایت #$shortDisputeId کا فیصلہ کر دیا گیا ہے۔',
            type: 'Dispute',
            isRead: false,
            createdAt: DateTime.now(),
          ),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              LocalizationService.isUrdu
                  ? 'شکایت کا فیصلہ درج کر دیا گیا: $actionTitle'
                  : 'Dispute adjudicated: $actionTitle',
            ),
            backgroundColor: HomeEaseTheme.actionFill,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        _loadAllData();
      }
    } catch (e) {
      debugPrint('Error adjudicating dispute: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dispute adjudication failed: $e'),
            backgroundColor: HomeEaseTheme.statusConflict,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: LocalizationService.direction,
      child: Scaffold(
        backgroundColor: HomeEaseTheme.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final bool isWide = constraints.maxWidth >= 900;
              if (isWide) {
                return _buildDesktopLayout();
              } else {
                return _buildMobileLayout();
              }
            },
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // DESKTOP / WEB LAYOUT (>= 900dp)
  // ===========================================================================
  Widget _buildDesktopLayout() {
    return Row(
      children: [
        // Persistent Left Sidebar (260dp width)
        _buildSidebar(),

        // Vertical Divider
        Container(
            width: 1, color: HomeEaseTheme.outline.withValues(alpha: 0.4)),

        // Main Content Pane
        Expanded(
          child: Column(
            children: [
              _buildTopHeader(isWide: true),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _buildActiveTabContent(isWide: true),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _adminBrandIcon(double size) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Image.asset(
        'assets/images/homeease_icon.png',
        fit: BoxFit.contain,
        excludeFromSemantics: true,
      ),
    );
  }

  Widget _buildSidebar() {
    final navItems = [
      {
        'title': LocalizationService.tr('platformAnalytics'),
        'icon': Icons.insights_rounded,
        'badge': 0
      },
      {
        'title': LocalizationService.tr('workerVerificationDesk'),
        'icon': Icons.verified_user_rounded,
        'badge': _pendingWorkersCount
      },
      {
        'title': LocalizationService.tr('disputeResolutionDesk'),
        'icon': Icons.gavel_rounded,
        'badge': _activeDisputesCount
      },
      {
        'title': LocalizationService.tr('systemAuditLogs'),
        'icon': Icons.history_edu_rounded,
        'badge': 0
      },
    ];

    return Container(
      width: 260,
      color: HomeEaseTheme.card,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo & Branding
          Row(
            children: [
              _adminBrandIcon(44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'HomeEase',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: HomeEaseTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      LocalizationService.tr('adminDashboard'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: HomeEaseTheme.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 28),

          // Navigation Links
          Expanded(
            child: ListView.separated(
              itemCount: navItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final item = navItems[index];
                final isSelected = _selectedTabIndex == index;
                final badgeCount = item['badge'] as int;

                final colors = Theme.of(context).colorScheme;
                return ListTile(
                  selected: isSelected,
                  selectedTileColor: colors.primaryContainer,
                  selectedColor: colors.onPrimaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: Icon(item['icon'] as IconData),
                  title: Text(item['title'] as String),
                  trailing:
                      badgeCount > 0 ? Badge(label: Text('$badgeCount')) : null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedTabIndex = index);
                  },
                );
              },
            ),
          ),

          // Admin Profile Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: HomeEaseTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: HomeEaseTheme.outline.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: HomeEaseTheme.brand.withValues(alpha: 0.15),
                  child: const Icon(Icons.admin_panel_settings_rounded,
                      size: 20, color: HomeEaseTheme.brand),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        LocalizationService.tr('administrator'),
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        SupabaseAuthService().currentUser?.email ??
                            'admin@homeease.com',
                        style: const TextStyle(
                            fontSize: 11, color: HomeEaseTheme.muted),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout_rounded),
              label: Text(LocalizationService.tr('logout')),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MOBILE LAYOUT (< 900dp)
  // ===========================================================================
  Widget _buildMobileLayout() {
    return Column(
      children: [
        _buildTopHeader(isWide: false),
        _buildMobileTabBar(),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildActiveTabContent(isWide: false),
        ),
      ],
    );
  }

  Widget _buildTopHeader({required bool isWide}) {
    final titles = [
      LocalizationService.tr('platformAnalytics'),
      LocalizationService.tr('workerVerificationDesk'),
      LocalizationService.tr('disputeResolutionDesk'),
      LocalizationService.tr('systemAuditLogs'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: HomeEaseTheme.card,
        border: Border(
          bottom:
              BorderSide(color: HomeEaseTheme.outline.withValues(alpha: 0.4)),
        ),
      ),
      child: Row(
        children: [
          if (!isWide) ...[
            _adminBrandIcon(38),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isWide
                      ? titles[_selectedTabIndex]
                      : LocalizationService.tr('homeEaseAdmin'),
                  style: TextStyle(
                    fontSize: isWide ? 20 : 16,
                    fontWeight: FontWeight.w800,
                    color: HomeEaseTheme.text,
                    letterSpacing: -0.3,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: HomeEaseTheme.statusVerified,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        LocalizationService.tr('abbottabadRegionalNode'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: HomeEaseTheme.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(LocalizationService.toggleLanguage);
              widget.onLanguageChanged?.call();
            },
            child: Text(LocalizationService.isUrdu ? 'English' : 'اردو'),
          ),
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _isLoading ? null : _loadAllData,
            tooltip: LocalizationService.tr('refresh'),
            icon: const Icon(Icons.refresh_rounded),
          ),
          if (!isWide)
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              tooltip: LocalizationService.tr('logout'),
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileTabBar() {
    final tabs = [
      {'label': LocalizationService.tr('platformAnalytics'), 'badge': 0},
      {
        'label': LocalizationService.tr('workerVerificationDesk'),
        'badge': _pendingWorkersCount
      },
      {
        'label': LocalizationService.tr('disputeResolutionDesk'),
        'badge': _activeDisputesCount
      },
      {'label': LocalizationService.tr('systemAuditLogs'), 'badge': 0},
    ];

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
        child: Row(
          children: [
            for (var index = 0; index < tabs.length; index++)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: AdminFilterChip(
                  label: tabs[index]['label'] as String,
                  badgeCount: tabs[index]['badge'] as int,
                  isSelected: _selectedTabIndex == index,
                  onTap: () => setState(() => _selectedTabIndex = index),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // ACTIVE TAB ROUTER
  // ===========================================================================
  Widget _buildActiveTabContent({required bool isWide}) {
    switch (_selectedTabIndex) {
      case 0:
        return AnalyticsDesk(
          bookings: _allBookings,
          workers: _allWorkers,
          disputes: _allDisputes,
          isWide: isWide,
          onRefresh: _loadAllData,
        );
      case 1:
        return VerificationDesk(
          workers: _allWorkers,
          isWide: isWide,
          onApproveWorker: _approveWorker,
          onRejectWorker: _rejectWorker,
          onRejectWithReason: (worker, reason) =>
              _rejectWorker(worker, reason: reason),
          onRefresh: _loadAllData,
        );
      case 2:
        return DisputesDesk(
          disputes: _allDisputes,
          isWide: isWide,
          userNamesById: {
            ..._profileNamesById,
            for (final w in _allWorkers) w.id: w.name,
          },
          onRefresh: _loadAllData,
          onAdjudicateDispute: _adjudicateDispute,
        );
      case 3:
        return AuditLogsDesk(
          auditService: _auditService,
          isWide: isWide,
          onRefresh: _loadAllData,
        );
      default:
        return AnalyticsDesk(
          bookings: _allBookings,
          workers: _allWorkers,
          disputes: _allDisputes,
          isWide: isWide,
        );
    }
  }
}
