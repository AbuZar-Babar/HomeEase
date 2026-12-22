import '../theme/home_ease_motion.dart';
import 'package:flutter/material.dart';

import '../services/supabase_auth_service.dart';
import '../services/worker_repository.dart';
import '../services/job_repository.dart';
import '../services/booking_repository.dart';
import '../services/chat_repository.dart';
import '../services/dispute_repository.dart';
import '../services/localization_service.dart';
import '../models/worker_profile.dart';
import '../screens/booking_request_screen.dart';
import '../screens/bookings_history_screen.dart';
import '../screens/dispute_report_screen.dart';
import '../screens/home_search_screen.dart';
import '../screens/messages_inbox_screen.dart';
import '../screens/need_picker_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/post_job_screen.dart';
import '../screens/rating_review_screen.dart';
import '../screens/service_agreement_screen.dart';
import '../screens/sign_in_screen.dart';
import '../screens/sign_up_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/worker_availability_screen.dart';
import '../screens/worker_dashboard_screen.dart';
import '../screens/worker_verification_gate_screen.dart';
import '../screens/worker_detail_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/worker_job_feed_screen.dart';
import '../screens/worker_list_screen.dart';
import '../screens/worker_map_screen.dart';
import '../screens/admin_dashboard_screen.dart';
import '../widgets/notification_modal_sheet.dart';
import '../services/audit_log_service.dart';
import '../theme/home_ease_theme.dart';
import '../widgets/app_scaffold.dart';

class HomeEaseFlow extends StatefulWidget {
  const HomeEaseFlow({super.key});

  @override
  State<HomeEaseFlow> createState() => _HomeEaseFlowState();
}

class _HomeEaseFlowState extends State<HomeEaseFlow> {
  AppStage _stage = AppStage.splash;
  WorkerProfile _selectedWorker = WorkerProfile.empty;
  final Set<String> _selectedServices = {};
  
  // Role & Session State
  String _currentUserRole = 'Household';
  String _workerVerificationStatus = 'PendingVerification'; // 'PendingVerification', 'Verified', 'Rejected', 'RejectedVerification'
  String? _submittedWorkerCnic;
  WorkerProfile? _currentWorkerProfile;
  String _selectedRoleForSignUp = 'Household';
  
  // Live Workers & Data State
  List<WorkerProfile> _liveWorkers = [];
  
  // Dynamic Lists for Local Mock State
  final List<Booking> _bookings = [];
  final List<NotificationModel> _notifications = [];
  final List<Dispute> _disputes = [];
  final List<JobPost> _jobPosts = []; // open jobs from all households (worker feed)
  final List<JobPost> _myJobPosts = []; // jobs posted by the signed-in household, any status
  final List<JobApplication> _jobApplications = [];
  late Booking _selectedBooking;

  // Initial Worker Availability Settings
  String _availabilityStatus = 'Available today';
  List<String> _availabilitySlots = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

  final List<AppStage> _stageHistory = [];
  NavDirection _navDirection = NavDirection.lateral;

  static const Set<AppStage> _tabStages = {
    AppStage.homeSearch,
    AppStage.postJob,
    AppStage.bookingsHistory,
    AppStage.messagesInbox,
    AppStage.workerDashboard,
    AppStage.workerJobFeed,
    AppStage.workerAvailability,
    AppStage.adminDashboard,
  };

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _restoreSession();
    await Future.wait([
      _loadLiveWorkers(),
      _loadLiveJobs(),
      _loadLiveBookings(),
    ]);
  }

  bool _isRootStage() {
    return _stage == AppStage.splash ||
        _stage == AppStage.onboarding ||
        _stage == AppStage.signIn ||
        (_currentUserRole.toLowerCase() == 'admin'
            ? _stage == AppStage.adminDashboard
            : (_currentUserRole.toLowerCase() == 'worker'
                ? _stage == AppStage.workerDashboard
                : _stage == AppStage.homeSearch));
  }

  void _goTo(AppStage stage, {bool clearHistory = false}) {
    _navDirection = (clearHistory || (_tabStages.contains(stage) && _tabStages.contains(_stage)))
        ? NavDirection.lateral
        : NavDirection.forward;
    if (clearHistory) {
      _stageHistory.clear();
    } else if (_stage != stage) {
      _stageHistory.add(_stage);
    }
    setState(() {
      _stage = stage;
    });
  }

  Future<void> _syncWorkerVerificationStatus() async {
    final workerId = SupabaseAuthService().currentUser?.id;
    if (workerId == null || workerId.isEmpty) return;
    final profile = await WorkerRepository().fetchWorkerProfileById(workerId);
    final status = profile?.verificationStatus ??
        await WorkerRepository().fetchWorkerVerificationStatus(workerId);
    if (!mounted) return;
    setState(() {
      _currentWorkerProfile = profile;
      _workerVerificationStatus = status;
      if (profile != null) {
        if (profile.formattedCnic != 'Not provided') {
          _submittedWorkerCnic = profile.formattedCnic;
        }
        if (profile.availability.isNotEmpty) {
          _availabilityStatus = profile.availability;
        }
        if (profile.availabilitySlots.isNotEmpty) {
          _availabilitySlots = List.from(profile.availabilitySlots);
        }
      }
    });
  }

  Future<void> _handleLogout() async {
    ChatRepository.instance.clearSession();
    await SupabaseAuthService().signOut();
    if (!mounted) return;
    setState(() {
      _bookings.clear();
      _myJobPosts.clear();
      _currentUserRole = 'Household';
      _workerVerificationStatus = 'PendingVerification';
      _submittedWorkerCnic = null;
      _currentWorkerProfile = null;
    });
    _goTo(AppStage.signIn, clearHistory: true);
  }

  void _goBack() {
    _navDirection = NavDirection.back;
    if (_stageHistory.isNotEmpty) {
      final prev = _stageHistory.removeLast();
      setState(() {
        _stage = prev;
      });
    } else {
      final roleLower = _currentUserRole.toLowerCase();
      final root = roleLower == 'admin'
          ? AppStage.adminDashboard
          : (roleLower == 'worker' ? AppStage.workerDashboard : AppStage.homeSearch);
      if (_stage != root) {
        setState(() {
          _stage = root;
        });
      }
    }
  }

  void _selectWorker(WorkerProfile worker, AppStage stage) {
    _navDirection = NavDirection.forward;
    if (_stage != stage) {
      _stageHistory.add(_stage);
    }
    setState(() {
      _selectedWorker = worker;
      _stage = stage;
    });
  }

  /// The soonest booking that still needs attention, for Home's
  /// "Your next booking" card.
  Booking? _nextActiveBooking() {
    final active = _bookings.where((b) => _isActiveBookingStatus(b.status)).toList()
      ..sort((a, b) => a.bookingDate.compareTo(b.bookingDate));
    return active.isEmpty ? null : active.first;
  }

  static bool _isActiveBookingStatus(String status) {
    final s = status.toLowerCase();
    return s == 'pending' || s == 'accepted' || s == 'in progress';
  }

  void _toggleService(String service) {
    setState(() {
      if (_selectedServices.contains(service)) {
        _selectedServices.remove(service);
      } else {
        _selectedServices.add(service);
      }
    });
  }

  int _getHouseholdTabIndex(AppStage stage) {
    switch (stage) {
      case AppStage.homeSearch:
        return 0;
      case AppStage.postJob:
        return 1;
      case AppStage.bookingsHistory:
        return 2;
      case AppStage.messagesInbox:
        return 3;
      default:
        return 0;
    }
  }

  void _onHouseholdTabTapped(int index) {
    switch (index) {
      case 0:
        _goTo(AppStage.homeSearch);
        break;
      case 1:
        _loadLiveJobs();
        _goTo(AppStage.postJob);
        break;
      case 2:
        _goTo(AppStage.bookingsHistory);
        break;
      case 3:
        _goTo(AppStage.messagesInbox);
        break;
    }
  }

  int _getWorkerTabIndex(AppStage stage) {
    switch (stage) {
      case AppStage.workerDashboard:
        return 0;
      case AppStage.workerJobFeed:
        return 1;
      case AppStage.bookingsHistory:
        return 2;
      case AppStage.messagesInbox:
        return 3;
      case AppStage.workerAvailability:
        return 4;
      default:
        return 0;
    }
  }

  void _onWorkerTabTapped(int index) {
    switch (index) {
      case 0:
        _goTo(AppStage.workerDashboard);
        break;
      case 1:
        _goTo(AppStage.workerJobFeed);
        break;
      case 2:
        _goTo(AppStage.bookingsHistory);
        break;
      case 3:
        _goTo(AppStage.messagesInbox);
        break;
      case 4:
        _goTo(AppStage.workerAvailability);
        break;
    }
  }

  Widget? _buildBottomNav() {
    if (_currentUserRole.toLowerCase() == 'admin' || _stage == AppStage.adminDashboard) {
      return null;
    }
    final isWorker = _currentUserRole.toLowerCase() == 'worker';
    if (isWorker) {
      final isRootWorkerStage = _stage == AppStage.workerDashboard ||
          _stage == AppStage.workerJobFeed ||
          _stage == AppStage.bookingsHistory ||
          _stage == AppStage.messagesInbox ||
          _stage == AppStage.workerAvailability;
      if (!isRootWorkerStage) return null;
      return ListenableBuilder(
        listenable: ChatRepository.instance,
        builder: (context, _) => HomeEaseBottomNav(
          currentIndex: _getWorkerTabIndex(_stage),
          onTap: _onWorkerTabTapped,
          isWorker: true,
          unreadCount: _getUnreadNotificationsCount(),
          unreadChatCount: ChatRepository.instance.unreadTotal,
        ),
      );
    } else {
      final isRootHouseholdStage = _stage == AppStage.homeSearch ||
          _stage == AppStage.postJob ||
          _stage == AppStage.bookingsHistory ||
          _stage == AppStage.messagesInbox;
      if (!isRootHouseholdStage) return null;
      return ListenableBuilder(
        listenable: ChatRepository.instance,
        builder: (context, _) => HomeEaseBottomNav(
          currentIndex: _getHouseholdTabIndex(_stage),
          onTap: _onHouseholdTabTapped,
          isWorker: false,
          unreadCount: _getUnreadNotificationsCount(),
          unreadChatCount: ChatRepository.instance.unreadTotal,
        ),
      );
    }
  }

  int _getUnreadNotificationsCount() {
    final serviceCount = NotificationService().unreadCount;
    final localCount = _notifications.where((n) => !n.isRead).length;
    return serviceCount > localCount ? serviceCount : localCount;
  }

  Future<void> _loadLiveWorkers() async {
    try {
      final workers = await WorkerRepository().fetchWorkers();
      if (mounted) {
        setState(() {
          _liveWorkers = workers;
          if (workers.isNotEmpty) {
            if (_selectedWorker.id.isEmpty || _selectedWorker.id == 'worker_1') {
              _selectedWorker = workers.first;
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading live workers: $e');
    }
  }

  Future<void> _loadLiveJobs() async {
    try {
      final jobs = await JobRepository().fetchOpenJobs();
      final apps = await JobRepository().fetchAllApplications();
      final user = SupabaseAuthService().currentUser;
      final isHousehold = user != null &&
          user.role.toLowerCase() != 'worker' &&
          user.role.toLowerCase() != 'admin';
      final myJobs = isHousehold
          ? await JobRepository().fetchJobsForEmployer(user.id)
          : <JobPost>[];
      if (mounted) {
        setState(() {
          _jobPosts.clear();
          _jobPosts.addAll(jobs);
          _myJobPosts.clear();
          _myJobPosts.addAll(myJobs);
          _jobApplications.clear();
          _jobApplications.addAll(apps);
        });
      }
    } catch (e) {
      debugPrint('Error loading live jobs: $e');
    }
  }

  Future<void> _loadLiveBookings() async {
    try {
      final user = SupabaseAuthService().currentUser;
      if (user == null) return;
      final isWorker = (user.role.toLowerCase() == 'worker') || (_currentUserRole == 'Worker');
      final effectiveId = user.id;
      final bookings = isWorker
          ? await BookingRepository().fetchBookingsForWorker(effectiveId)
          : await BookingRepository().fetchBookingsForHousehold(effectiveId);

      if (mounted) {
        setState(() {
          _bookings.clear();
          _bookings.addAll(bookings);
        });
      }
    } catch (e) {
      debugPrint('Error loading live bookings: $e');
    }
  }

  /// Asks the household for the start and end time of a booking created from
  /// an accepted bid. Returns null if cancelled.
  Future<({TimeOfDay start, TimeOfDay end})?> _pickBookingWindow(BuildContext context) async {
    final isUrdu = LocalizationService.isUrdu;
    final start = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 9, minute: 0),
      helpText: isUrdu ? 'کام شروع ہونے کا وقت' : 'Start time',
    );
    if (start == null || !context.mounted) return null;
    final defaultEnd = TimeOfDay(hour: (start.hour + 3).clamp(0, 23), minute: start.minute);
    final end = await showTimePicker(
      context: context,
      initialTime: defaultEnd,
      helpText: isUrdu ? 'کام ختم ہونے کا وقت' : 'End time',
    );
    if (end == null || !context.mounted) return null;
    if (end.hour * 60 + end.minute <= start.hour * 60 + start.minute) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: HomeEaseTheme.statusConflict,
          content: Text(isUrdu
              ? 'اختتامی وقت شروع کے وقت کے بعد ہونا چاہیے۔'
              : 'End time must be after the start time.'),
        ),
      );
      return null;
    }
    return (start: start, end: end);
  }

  Future<void> _restoreSession() async {
    try {
      final user = await SupabaseAuthService().restoreSession();
      if (mounted && user != null) {
        setState(() {
          _currentUserRole = user.role;
        });
        if (user.role.toLowerCase() == 'worker') {
          await _syncWorkerVerificationStatus();
        }
        await NotificationService().fetchNotifications(userId: user.id);
        await ChatRepository.instance.startRealtimeSync(user.id);
        await _loadLiveBookings();
      }
    } catch (e) {
      debugPrint('Error restoring session: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isRootStage() && _stageHistory.isEmpty,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _goBack();
        }
      },
      child: AnimatedSwitcher(
        duration: HomeEaseMotion.duration(context, const Duration(milliseconds: 260)),
        transitionBuilder: (child, animation) {
          return HomeEaseMotion.pageTransition(
            child: child,
            animation: animation,
            direction: _navDirection,
            isIncoming: child.key == ValueKey(_stage),
            textDirection: Directionality.of(context),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_stage),
          child: _buildStageContent(context),
        ),
      ),
    );
  }

  Widget _buildStageContent(BuildContext context) {
    switch (_stage) {
      case AppStage.splash:
        return SplashScreen(onAnimationComplete: () async {
          final auth = SupabaseAuthService();
          if (auth.isAuthenticated) {
            final user = auth.currentUser;
            if (user != null && user.role.toLowerCase() == 'admin') {
              setState(() {
                _currentUserRole = 'Admin';
              });
              _goTo(AppStage.adminDashboard, clearHistory: true);
            } else if (user != null && user.role.toLowerCase() == 'worker') {
              setState(() {
                _currentUserRole = 'Worker';
              });
              await _syncWorkerVerificationStatus();
              await _loadLiveBookings();
              await NotificationService().fetchNotifications(userId: user.id);
              await ChatRepository.instance.startRealtimeSync(user.id);
              if (!mounted) return;
              _goTo(AppStage.workerDashboard, clearHistory: true);
            } else {
              setState(() {
                _currentUserRole = 'Household';
              });
              await _loadLiveBookings();
              await NotificationService().fetchNotifications(userId: user?.id);
              if (user != null) {
                await ChatRepository.instance.startRealtimeSync(user.id);
              }
              if (!mounted) return;
              _goTo(AppStage.homeSearch, clearHistory: true);
            }
          } else {
            _goTo(AppStage.onboarding);
          }
        });
        
      case AppStage.onboarding:
        return OnboardingScreen(onFinished: () => _goTo(AppStage.signIn));
        
      case AppStage.signIn:
        return SignInScreen(
          onSignIn: () async {
            final user = SupabaseAuthService().currentUser;
            setState(() {
              _currentUserRole = 'Household';
            });
            await _loadLiveBookings();
            await _loadLiveWorkers();
            await _loadLiveJobs();
            await NotificationService().fetchNotifications(userId: user?.id);
            if (user != null) {
              await ChatRepository.instance.startRealtimeSync(user.id);
            }
            if (!mounted) return;
            _goTo(AppStage.homeSearch, clearHistory: true);
          },
          onWorkerSignIn: () async {
            final user = SupabaseAuthService().currentUser;
            setState(() {
              _currentUserRole = 'Worker';
            });
            await _syncWorkerVerificationStatus();
            await _loadLiveBookings();
            await _loadLiveJobs();
            await NotificationService().fetchNotifications(userId: user?.id);
            if (user != null) {
              await ChatRepository.instance.startRealtimeSync(user.id);
            }
            if (!mounted) return;
            _goTo(AppStage.workerDashboard, clearHistory: true);
          },
          onAdminSignIn: () {
            final adminEmail = SupabaseAuthService().currentUser?.email ?? 'Admin';
            setState(() {
              _currentUserRole = 'Admin';
            });
            AuditLogService().logEvent(
              actionType: 'auth',
              title: 'Admin Session Authenticated',
              description: 'System Administrator logged in to governance terminal.',
              actor: 'Admin ($adminEmail)',
              severity: 'info',
            );
            _goTo(AppStage.adminDashboard, clearHistory: true);
          },
          onCreateAccount: (role) {
            setState(() {
              _selectedRoleForSignUp = role;
            });
            _goTo(AppStage.signUp);
          },
        );
        
      case AppStage.signUp:
        return SignUpScreen(
          initialRole: _selectedRoleForSignUp,
          onCreateAccount: (role, data) async {
            try {
              final auth = SupabaseAuthService();
              final createdUser = await auth.signUp(
                name: data['name'],
                email: data['email'],
                phone: data['phone'],
                password: data['password'],
                role: role,
                tradeData: role == 'Worker' ? data : null,
              );
              if (createdUser == null) {
                final errMsg = auth.lastAuthError ??
                    'Registration failed. Please verify your details and try again.';
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(errMsg),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                }
                return;
              }
              if (!mounted) return;
              if (auth.client != null && auth.currentSession == null) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(LocalizationService.isUrdu
                        ? 'اپنی ای میل کی تصدیق کریں، پھر سائن ان کریں۔'
                        : 'Confirm your email, then sign in.'),
                  ));
                }
                _goTo(AppStage.signIn, clearHistory: true);
                return;
              }
              setState(() {
                _currentUserRole = role;
              });
              await _loadLiveBookings();
              await NotificationService().fetchNotifications(userId: createdUser.id);
              await ChatRepository.instance.startRealtimeSync(createdUser.id);
              if (!mounted) return;
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Account created as $role successfully.')),
                );
              }
              if (role == 'Household') {
                _goTo(AppStage.homeSearch, clearHistory: true);
              } else {
                setState(() {
                  _workerVerificationStatus = 'PendingVerification';
                  _submittedWorkerCnic = data['cnic']?.toString();
                });
                await _syncWorkerVerificationStatus();
                if (!mounted) return;
                _goTo(AppStage.workerDashboard, clearHistory: true);
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error creating account: $e'),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            }
          },
          onBack: () => _goTo(AppStage.signIn),
          onSignIn: () => _goTo(AppStage.signIn),
        );
        
      case AppStage.homeSearch:
        return HomeSearchScreen(
          services: const [
            'Cook',
            'Cleaner',
            'Nanny',
            'Caregiver',
            'Maid',
            'Electrician',
            'Plumber',
            'Painter',
            'Carpenter',
          ],
          selectedServices: _selectedServices,
          featuredWorkers: _liveWorkers,
          onToggleService: _toggleService,
          onOpenWorkers: () => _goTo(AppStage.workerList),
          onOpenWorker: (worker) => _selectWorker(worker, AppStage.workerDetail),
          onOpenWorkerMap: () => _goTo(AppStage.workerMap),
          onOpenNeedPicker: () => _goTo(AppStage.needPicker),
          activeBookingsCount: _bookings.where((b) => _isActiveBookingStatus(b.status)).length,
          completedBookingsCount: _bookings.where((b) => b.status.toLowerCase() == 'completed').length,
          postedJobsCount: _myJobPosts.length,
          nextBooking: _nextActiveBooking(),
          onLogout: _handleLogout,
          onOpenBookings: () => _goTo(AppStage.bookingsHistory),
          onOpenNotifications: () => NotificationModalSheet.show(context),
          unreadNotificationsCount: _getUnreadNotificationsCount(),
          onOpenPostJob: () => _goTo(AppStage.postJob),
          onOpenProfile: () => _goTo(AppStage.profile),
          onLanguageChanged: () => setState(() {}),
          bottomNavigationBar: _buildBottomNav(),
        );

      case AppStage.needPicker:
        return NeedPickerScreen(
          userName: SupabaseAuthService().currentUser?.fullName,
          onBack: _goBack,
          onFindMatch: (category) {
            setState(() {
              _selectedServices
                ..clear()
                ..add(category);
            });
            _goTo(AppStage.workerList);
          },
        );

      case AppStage.workerMap:
        return WorkerMapScreen(
          workers: _liveWorkers,
          onSelectWorker: (w) => _selectWorker(w, AppStage.workerDetail),
          onBack: _goBack,
        );
        
      case AppStage.workerList:
        return WorkerListScreen(
          workers: _liveWorkers,
          initialCategory: _selectedServices.length == 1
              ? _selectedServices.first
              : 'All',
          onBack: _goBack,
          onSelectWorker: (worker) => _selectWorker(worker, AppStage.workerDetail),
        );
        
      case AppStage.workerDetail:
        return WorkerDetailScreen(
          worker: _selectedWorker,
          onBack: _goBack,
          onBookNow: () => _goTo(AppStage.bookingRequest),
        );
        
      case AppStage.bookingRequest:
        return BookingRequestScreen(
          worker: _selectedWorker,
          onBack: _goBack,
          onSubmit: (createdBooking) {
            setState(() {
              _bookings.insert(0, createdBooking);

              // Add notification
              _notifications.add(
                NotificationModel(
                  id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
                  userId: createdBooking.householdId,
                  title: 'Booking Request Sent',
                  message: 'Booking request sent to ${_selectedWorker.name}. Waiting for acceptance.',
                  type: 'Booking',
                  isRead: false,
                  createdAt: DateTime.now(),
                ),
              );
            });
            _goTo(AppStage.bookingsHistory);
          },
        );
        
      case AppStage.bookingsHistory:
        final user = SupabaseAuthService().currentUser;
        final isWorker = (_currentUserRole.toLowerCase() == 'worker') || (user?.role.toLowerCase() == 'worker');
        final currentId = user?.id ??
            (isWorker
                ? '00000000-0000-0000-0000-000000000010'
                : '00000000-0000-0000-0000-000000000001');
        final relevantBookings = _bookings.where((b) {
          return isWorker
              ? IdMapping.matchesWorker(b.workerId, currentId)
              : IdMapping.matchesHousehold(b.householdId, currentId);
        }).toList();
        return BookingsHistoryScreen(
          bookings: relevantBookings,
          workers: _liveWorkers,
          onBack: null,
          roleBadge: isWorker ? 'Worker' : 'Household',
          onToggleLanguage: () => setState(() {}),
          onOpenNotifications: () => NotificationModalSheet.show(context),
          unreadNotificationsCount: _getUnreadNotificationsCount(),
          onLogout: _handleLogout,
          bottomNavigationBar: _buildBottomNav(),
          onRefresh: _loadLiveBookings,
          onStatusChanged: (updated) {
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, updated.id));
              if (index != -1) {
                _bookings[index] = updated;
              } else {
                _bookings.insert(0, updated);
              }
            });
          },
          onSelectBooking: (booking) {
            setState(() {
              _selectedBooking = booking;
            });
            _goTo(AppStage.serviceAgreement);
          },
          onRateBooking: (booking) {
            setState(() {
              _selectedBooking = booking;
            });
            _goTo(AppStage.ratingReview);
          },
          onRaiseDispute: (booking) {
            setState(() {
              _selectedBooking = booking;
            });
            _goTo(AppStage.disputeReport);
          },
        );
        
      case AppStage.serviceAgreement:
        final allWorkers = _liveWorkers;
        final worker = allWorkers.firstWhere(
          (w) => IdMapping.matchesWorker(w.id, _selectedBooking.workerId),
          orElse: () => WorkerProfile(
            id: _selectedBooking.workerId,
            name: 'Service Worker',
            role: _selectedBooking.serviceCategoryId,
            rating: 0,
            rate: 'PKR ${_selectedBooking.agreedAmount.toStringAsFixed(0)}',
            experience: 'Not specified',
            availability: 'Available',
            location: _selectedBooking.address,
            description: '',
            highlight: '',
          ),
        );
        return ServiceAgreementScreen(
          booking: _selectedBooking,
          worker: worker,
          isWorker: _currentUserRole == 'Worker',
          onBack: () {
            if (_currentUserRole == 'Household') {
              _goTo(AppStage.bookingsHistory);
            } else {
              _goTo(AppStage.workerDashboard);
            }
          },
          onPaymentCompleted: (result) async {
            // ServiceAgreementScreen has already saved the payment (and only
            // calls this on success); just mirror it in the local list.
            if (mounted) {
              setState(() {
                final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, _selectedBooking.id));
                final updated = _selectedBooking.copyWith(
                  status: 'Completed',
                  paymentStatus: 'confirmed',
                  paymentMethod: result.mode.dbValue,
                  transactionId: result.txId,
                );
                if (index != -1) {
                  _bookings[index] = updated;
                }
                _selectedBooking = updated;
              });
            }
            if (mounted) {
              setState(() {
                _notifications.add(
                  NotificationModel(
                    id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
                    userId: SupabaseAuthService().currentUser?.id ?? _selectedBooking.householdId,
                    title: 'Payment Successful',
                    message: 'Your payment (${result.mode.displayName}) TxID ${result.txId} has been confirmed.',
                    type: 'Payment',
                    isRead: false,
                    createdAt: DateTime.now(),
                  ),
                );
              });
            }
          },
          onVerifyArrival: () async {
            // With a backend, verify_arrival_otp has already moved the booking
            // to in_progress server-side; this call is an idempotent sync.
            try {
              final updated = await BookingRepository().updateBookingStatus(_selectedBooking.id, 'In Progress');
              if (!mounted) return;
              setState(() {
                final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, _selectedBooking.id));
                if (index != -1) {
                  _bookings[index] = updated;
                }
                _selectedBooking = updated;
              });
            } catch (_) {
              if (mounted) {
                setState(() {
                  final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, _selectedBooking.id));
                  final updated = _selectedBooking.copyWith(status: 'In Progress');
                  if (index != -1) {
                    _bookings[index] = updated;
                  }
                  _selectedBooking = updated;
                });
              }
            }
          },
          onSubmitReceipt: (txId, receiptPath) async {
            // Preserve Escrow Hold: do NOT mark Booking Completed until worker confirms payment receipt!
            final synced = _selectedBooking.copyWith(
              paymentStatus: 'payment_sent',
              transactionId: txId.isNotEmpty ? txId : _selectedBooking.transactionId,
              receiptUrl: receiptPath.isNotEmpty ? receiptPath : _selectedBooking.receiptUrl,
            );
            if (!mounted) return;
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, _selectedBooking.id));
              if (index != -1) {
                _bookings[index] = synced;
              }
              _selectedBooking = synced;
              _notifications.add(
                NotificationModel(
                  id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
                  userId: SupabaseAuthService().currentUser?.id ?? _selectedBooking.householdId,
                  title: 'Payment Sent to Escrow',
                  message: 'Your payment receipt ($txId) was uploaded. Awaiting worker confirmation.',
                  type: 'Payment',
                  isRead: false,
                  createdAt: DateTime.now(),
                ),
              );
            });
            await NotificationService().addNotification(
              NotificationModel(
                id: 'notif_escrow_${DateTime.now().millisecondsSinceEpoch}',
                userId: _selectedBooking.workerId,
                title: 'Payment Receipt Submitted',
                titleUrdu: 'گھریلو صارف نے ادائیگی کی رسید بھیج دی ہے',
                message: 'Household submitted payment receipt${txId.isNotEmpty ? " ($txId)" : ""}. Please verify and confirm.',
                messageUrdu: 'براہ کرم رسید چیک کر کے ادائیگی موصول ہونے کی تصدیق کریں۔',
                type: 'Payment',
                isRead: false,
                createdAt: DateTime.now(),
              ),
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment receipt submitted! Awaiting worker confirmation.')),
              );
              _goTo(AppStage.bookingsHistory);
            }
          },
          onConfirmPayment: () async {
            // ServiceAgreementScreen has already saved the confirmation and
            // only calls this on success; just mirror it in the local list.
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, _selectedBooking.id));
              final updated = _selectedBooking.copyWith(status: 'Completed', paymentStatus: 'confirmed');
              if (index != -1) {
                _bookings[index] = updated;
              }
              _selectedBooking = updated;
            });
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Payment confirmed! Job completed.')),
              );
              _goTo(AppStage.workerDashboard);
            }
          },
          onRaiseDispute: () {
            _goTo(AppStage.disputeReport);
          },
          onPaymentDisputeSubmitted: () async {
            await _loadLiveBookings();
            if (mounted) {
              _goTo(AppStage.workerDashboard);
            }
          },
        );
        
      case AppStage.disputeReport:
        return DisputeReportScreen(
          booking: _selectedBooking,
          onBack: _goBack,
          onSubmit: (category, desc, proof) async {
            final currentUser = SupabaseAuthService().currentUser;
            final isWorkerComplainant = (_currentUserRole.toLowerCase() == 'worker') ||
                (currentUser?.role.toLowerCase() == 'worker') ||
                (currentUser != null &&
                    IdMapping.matchesWorker(_selectedBooking.workerId, currentUser.id));
            final complainantId = isWorkerComplainant
                ? (currentUser?.id ?? _selectedBooking.workerId)
                : (currentUser?.id ?? _selectedBooking.employerId);
            final respondentId = isWorkerComplainant
                ? _selectedBooking.employerId
                : _selectedBooking.workerId;

            try {
              final createdDispute = await DisputeRepository().createDispute(
                bookingId: _selectedBooking.id,
                complainantId: complainantId,
                respondentId: respondentId,
                category: category,
                description: desc,
                evidencePath: proof,
              );
              try {
                final updatedBooking =
                    await BookingRepository().updateBookingStatus(_selectedBooking.id, 'Disputed');
                if (mounted) {
                  final bIdx = _bookings.indexWhere(
                      (b) => IdMapping.matchesBooking(b.id, updatedBooking.id));
                  if (bIdx != -1) {
                    _bookings[bIdx] = updatedBooking;
                  }
                  _selectedBooking = updatedBooking;
                }
              } catch (_) {}

              final shortBookingId = _selectedBooking.id.length > 8
                  ? _selectedBooking.id.substring(0, 8)
                  : _selectedBooking.id;
              final actorLabel = isWorkerComplainant
                  ? 'Worker (${currentUser?.fullName ?? complainantId})'
                  : 'Household (${currentUser?.fullName ?? complainantId})';

              AuditLogService().logEvent(
                actionType: 'dispute',
                title: 'Dispute Filed ($category)',
                description:
                    'Dispute #${createdDispute.id.length > 8 ? createdDispute.id.substring(0, 8) : createdDispute.id} opened for booking #$shortBookingId.',
                actor: actorLabel,
                severity: 'warning',
              );

              if (respondentId.isNotEmpty) {
                await NotificationService().addNotification(
                  NotificationModel(
                    id: 'notif_disp_resp_${DateTime.now().millisecondsSinceEpoch}',
                    userId: respondentId,
                    title: 'Dispute Filed Against Booking',
                    titleUrdu: 'بکنگ کے خلاف تنازعہ درج کیا گیا ہے',
                    message:
                        'A "$category" dispute was filed for booking #$shortBookingId and sent to Admin for review.',
                    messageUrdu:
                        'بکنگ #$shortBookingId کے لیے "$category" کا تنازعہ درج کر کے ایڈمن کو بھیج دیا گیا ہے۔',
                    type: 'Dispute',
                    isRead: false,
                    createdAt: DateTime.now(),
                  ),
                );
              }

              await NotificationService().addNotification(
                NotificationModel(
                  id: 'notif_disp_comp_${DateTime.now().millisecondsSinceEpoch}',
                  userId: complainantId,
                  title: 'Dispute Filed',
                  titleUrdu: 'تنازعہ درج کر لیا گیا',
                  message:
                      'A dispute for "$category" has been recorded under status "open" and submitted for administrative arbitration.',
                  messageUrdu:
                      'تنازعہ برائے "$category" کامیابی کے ساتھ "open" حیثیت میں درج کر لیا گیا۔',
                  type: 'Dispute',
                  isRead: false,
                  createdAt: DateTime.now(),
                ),
              );

              if (mounted) {
                setState(() {
                  _disputes.removeWhere((d) => d.id == createdDispute.id);
                  _disputes.insert(0, createdDispute);
                  _notifications.add(
                    NotificationModel(
                      id: 'notif_${DateTime.now().millisecondsSinceEpoch}',
                      userId: complainantId,
                      title: 'Dispute Filed',
                      message: LocalizationService.isUrdu
                          ? 'تنازعہ برائے "$category" کامیابی کے ساتھ "open" حیثیت میں درج کر لیا گیا۔'
                          : 'A dispute for "$category" has been recorded under status "open" and submitted for administrative arbitration.',
                      type: 'Dispute',
                      isRead: false,
                      createdAt: DateTime.now(),
                    ),
                  );
                });
              }

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      LocalizationService.isUrdu
                          ? 'تنازعہ کامیابی سے درج کر لیا گیا ہے (حیثیت: کھلا)۔ بکنگ کی تاریخ محفوظ ہے اور ایڈمن اس کا جائزہ لے گا۔'
                          : 'Dispute recorded under status "open" and submitted for administrative arbitration while booking history remains untouched.',
                    ),
                  ),
                );
              }
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: HomeEaseTheme.statusConflict,
                    content: Text(
                      LocalizationService.isUrdu
                          ? 'تنازعہ درج کرنے میں خرابی پیش آگئی: $e'
                          : 'Failed to record dispute: $e',
                    ),
                  ),
                );
              }
              return;
            }

            _goTo(AppStage.bookingsHistory);
          },
        );
        
      case AppStage.ratingReview:
        final allWorkers = _liveWorkers;
        final worker = allWorkers.firstWhere(
          (w) => IdMapping.matchesWorker(w.id, _selectedBooking.workerId),
          orElse: () => allWorkers.isNotEmpty ? allWorkers.first : WorkerProfile.empty,
        );
        return RatingReviewScreen(
          booking: _selectedBooking,
          worker: worker,
          onBack: _goBack,
          onSubmit: (rating, comment) async {
            final updatedWorkers = await WorkerRepository().fetchWorkers();
            if (mounted) {
              setState(() {
                _liveWorkers = updatedWorkers;
              });
            }
            _goTo(AppStage.bookingsHistory);
          },
        );
        
      case AppStage.workerDashboard:
        if (_workerVerificationStatus != 'Verified') {
          return WorkerVerificationGateScreen(
            verificationStatus: _workerVerificationStatus,
            workerName: _currentWorkerProfile?.name ??
                SupabaseAuthService().currentUser?.fullName,
            cnic: _submittedWorkerCnic ?? _currentWorkerProfile?.formattedCnic,
            location: _currentWorkerProfile?.location,
            cnicDocUrl: _currentWorkerProfile?.cnicDocUrl,
            rejectionReason: _currentWorkerProfile?.rejectionReason,
            onRefreshStatus: () async {
              await _syncWorkerVerificationStatus();
              await _loadLiveBookings();
              await NotificationService().fetchNotifications(
                userId: SupabaseAuthService().currentUser?.id,
              );
            },
            onLogout: _handleLogout,
          );
        }
        final currentWorkerId = SupabaseAuthService().currentUser?.id ?? '00000000-0000-0000-0000-000000000010';
        final workerBookings = _bookings.where((b) => IdMapping.matchesWorker(b.workerId, currentWorkerId)).toList();
        return WorkerDashboardScreen(
          bookings: workerBookings,
          verificationStatus: _workerVerificationStatus,
          workerName: _currentWorkerProfile?.name ?? SupabaseAuthService().currentUser?.fullName,
          currentWorker: _currentWorkerProfile,
          onRefresh: () async {
            await _syncWorkerVerificationStatus();
            await _loadLiveBookings();
          },
          onAcceptBooking: (booking) {
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, booking.id));
              if (index != -1) {
                _bookings[index] = booking;
              } else {
                _bookings.insert(0, booking);
              }
            });
          },
          onRejectBooking: (booking) {
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, booking.id));
              if (index != -1) {
                _bookings[index] = booking;
              } else {
                _bookings.insert(0, booking);
              }
            });
          },
          onCompleteBooking: (booking) {
            setState(() {
              final index = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, booking.id));
              if (index != -1) {
                _bookings[index] = booking;
              } else {
                _bookings.insert(0, booking);
              }
            });
          },
          onManageAvailability: () => _goTo(AppStage.workerAvailability),
          onOpenNotifications: () => NotificationModalSheet.show(context),
          unreadNotificationsCount: _getUnreadNotificationsCount(),
          onSelectBooking: (booking) {
            setState(() {
              _selectedBooking = booking;
            });
            _goTo(AppStage.serviceAgreement);
          },
          onBrowseAvailableJobs: () => _goTo(AppStage.workerJobFeed),
          onLanguageChanged: () => setState(() {}),
          bottomNavigationBar: _buildBottomNav(),
          onLogout: _handleLogout,
        );
        
      case AppStage.workerAvailability:
        return WorkerAvailabilityScreen(
          initialStatus: _availabilityStatus,
          initialSlots: _availabilitySlots,
          verificationStatus: _workerVerificationStatus,
          onBack: null,
          roleBadge: 'Worker',
          onToggleLanguage: () => setState(() {}),
          onOpenNotifications: () => NotificationModalSheet.show(context),
          unreadNotificationsCount: _getUnreadNotificationsCount(),
          onLogout: _handleLogout,
          bottomNavigationBar: _buildBottomNav(),
          onSave: (status, slots) async {
            final workerId = SupabaseAuthService().currentUser?.id ?? '00000000-0000-0000-0000-000000000010';
            await WorkerRepository().updateWorkerAvailability(
              workerId: workerId,
              status: status,
              slots: slots,
            );
            final updatedWorkers = await WorkerRepository().fetchWorkers();
            if (mounted) {
              setState(() {
                _availabilityStatus = status;
                _availabilitySlots = slots;
                _liveWorkers = updatedWorkers;
              });
            }
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    LocalizationService.isUrdu
                        ? 'دستیابی کی ترتیبات کامیابی کے ساتھ محفوظ ہو گئیں۔'
                        : 'Availability settings updated successfully.',
                  ),
                ),
              );
            }
            _goTo(AppStage.workerDashboard);
          },
        );
        
      case AppStage.postJob:
        return PostJobScreen(
          existingJobs: _myJobPosts,
          applications: _jobApplications,
          onAcceptApplication: (app) async {
            // Jobs only carry a date, so ask the household for the time window
            // instead of silently booking a fixed 9:00–12:00 slot.
            final window = await _pickBookingWindow(context);
            if (window == null) return;
            try {
              // Locate target job
              final targetJob = [..._myJobPosts, ..._jobPosts].firstWhere(
                (j) => IdMapping.matchesJob(j.id, app.jobPostId),
                orElse: () => JobPost(
                  id: app.jobPostId,
                  householdId: SupabaseAuthService().currentUser?.id ?? '00000000-0000-0000-0000-000000000001',
                  householdName: 'Household Employer',
                  title: 'Domestic Task',
                  serviceCategory: 'Cleaner',
                  description: 'Task agreed via accepted proposal',
                  city: 'Abbottabad',
                  area: 'Mandian',
                  latitude: 34.1983,
                  longitude: 73.2425,
                  budget: app.proposedRate > 0 ? app.proposedRate : 2500,
                  requiredDate: DateTime.now().add(const Duration(days: 1)),
                  status: 'assigned',
                  createdAt: DateTime.now(),
                ),
              );

              // Create the confirmed booking at the agreed rate
              final confirmedBooking = await BookingRepository().synthesizeConfirmedBooking(
                job: targetJob,
                application: app,
                startTime: window.start,
                endTime: window.end,
              );

              // Only once the booking exists (no time clash), mark the bid
              // accepted and the job assigned.
              await JobRepository().acceptApplication(app.id, jobId: app.jobPostId);

              // 3. Mutate _jobApplications, _jobPosts, _bookings, set _selectedBooking = confirmedBooking
              if (!mounted) return;
              setState(() {
                final appIdx = _jobApplications.indexWhere((a) => a.id == app.id);
                if (appIdx != -1) {
                  _jobApplications[appIdx] = app.copyWith(status: 'accepted');
                }
                for (var i = 0; i < _jobApplications.length; i++) {
                  if (_jobApplications[i].id != app.id && IdMapping.matchesJob(_jobApplications[i].jobPostId, app.jobPostId)) {
                    _jobApplications[i] = _jobApplications[i].copyWith(status: 'rejected');
                  }
                }

                // Assigned jobs leave the open feed but stay in "Your Posted Gigs".
                _jobPosts.removeWhere((j) => IdMapping.matchesJob(j.id, app.jobPostId));
                final myIdx = _myJobPosts.indexWhere((j) => IdMapping.matchesJob(j.id, app.jobPostId));
                if (myIdx != -1) {
                  _myJobPosts[myIdx] = _myJobPosts[myIdx].copyWith(status: 'assigned');
                }

                final bIdx = _bookings.indexWhere((b) => IdMapping.matchesBooking(b.id, confirmedBooking.id));
                if (bIdx != -1) {
                  _bookings[bIdx] = confirmedBooking;
                } else {
                  _bookings.insert(0, confirmedBooking);
                }

                _selectedBooking = confirmedBooking;
              });

              // 4. Immediately transition to AppStage.serviceAgreement
              _goTo(AppStage.serviceAgreement);
            } catch (e) {
              debugPrint('Error accepting application: $e');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error accepting bid: $e')),
                );
              }
            }
          },
          onJobPosted: (newJob) {
            setState(() {
              _jobPosts.insert(0, newJob);
              _myJobPosts.insert(0, newJob);
            });
            _goTo(AppStage.homeSearch);
          },
          onBack: null,
          bottomNavigationBar: _buildBottomNav(),
        );

      case AppStage.workerJobFeed:
        final allWorkers = _liveWorkers;
        final currentWorkerId = SupabaseAuthService().currentUser?.id ?? '00000000-0000-0000-0000-000000000010';
        final activeWorker = _currentWorkerProfile ??
            allWorkers.firstWhere(
              (w) => IdMapping.matchesWorker(w.id, currentWorkerId),
              orElse: () => WorkerProfile(
                id: currentWorkerId,
                name: SupabaseAuthService().currentUser?.fullName ?? 'Worker',
                role: 'Worker',
                rating: 0,
                rate: 'Rate not set',
                experience: 'Not specified',
                availability: _availabilityStatus,
                location: 'Not specified',
                description: '',
                highlight: _workerVerificationStatus,
              ),
            );
        return WorkerJobFeedScreen(
          jobPosts: _jobPosts,
          currentWorker: activeWorker,
          onApply: (application) {
            setState(() {
              _jobApplications.insert(0, application);
            });
          },
          onBack: null,
          bottomNavigationBar: _buildBottomNav(),
          onLogout: _handleLogout,
        );

      case AppStage.profile:
        final user = SupabaseAuthService().currentUser;
        final currentId = user?.id ?? '00000000-0000-0000-0000-000000000001';
        final userBookings = _bookings.where((b) => IdMapping.matchesHousehold(b.householdId, currentId)).toList();
        final userGigsCount = _myJobPosts.where((j) => IdMapping.matchesHousehold(j.householdId, currentId)).length;
        return ProfileScreen(
          userRole: _currentUserRole,
          totalBookings: userBookings.length,
          totalPostedGigs: userGigsCount,
          primaryLocality: _currentWorkerProfile?.location ??
              (userBookings.isNotEmpty ? userBookings.first.address : null),
          onLanguageChanged: () => setState(() {}),
          bottomNavigationBar: _buildBottomNav(),
          onBack: _goBack,
          onProfileUpdated: () {
            _loadLiveWorkers();
            _syncWorkerVerificationStatus();
            setState(() {});
          },
          onLogout: _handleLogout,
        );

      case AppStage.messagesInbox:
        final user = SupabaseAuthService().currentUser;
        final isWorker = (_currentUserRole.toLowerCase() == 'worker') ||
            (user?.role.toLowerCase() == 'worker');
        return MessagesInboxScreen(
          currentUserId: user?.id,
          roleBadge: isWorker ? 'Worker' : 'Household',
          onToggleLanguage: () => setState(() {}),
          onOpenNotifications: () => NotificationModalSheet.show(context),
          unreadNotificationsCount: _getUnreadNotificationsCount(),
          onLogout: _handleLogout,
          bottomNavigationBar: _buildBottomNav(),
        );

      case AppStage.adminDashboard:
        return AdminDashboardScreen(
          onLogout: () async {
            final adminEmail = SupabaseAuthService().currentUser?.email ?? 'Admin';
            AuditLogService().logEvent(
              actionType: 'auth',
              title: 'Admin Session Terminated',
              description: 'System Administrator logged out safely.',
              actor: 'Admin ($adminEmail)',
              severity: 'info',
            );
            await _handleLogout();
          },
          onLanguageChanged: () => setState(() {}),
        );
    }
  }
}

enum AppStage {
  splash,
  onboarding,
  signIn,
  signUp,
  homeSearch,
  needPicker,
  workerList,
  workerDetail,
  workerMap,
  bookingRequest,
  bookingsHistory,
  serviceAgreement,
  disputeReport,
  ratingReview,
  workerDashboard,
  workerAvailability,
  postJob,
  workerJobFeed,
  messagesInbox,
  profile,
  adminDashboard,
}
