import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../theme/app_theme.dart';
import '../../utils/launch_utils.dart';
import '../../utils/responsive.dart';
import '../../widgets/glass_toast.dart';
import '../../utils/text_formatters.dart';
import '../../services/repository.dart';
import '../../services/qr_share_service.dart';
import '../../services/app_version_service.dart';
import '../../services/deep_link_service.dart';
import '../../services/fcm_service.dart';
import '../../models/member.dart';
import '../../models/dashboard_models.dart';
import '../auth/login_screen.dart';
import '../auth/pending_verification_screen.dart';
import '../admin/admin_management_views.dart';
import '../attendance/event_attendance_screen.dart';
import '../attendance/events_card_list_view.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/family_qr_widgets.dart';
import '../../widgets/offline_status_banner.dart';
import '../../widgets/staggered_entrance.dart';
import '../../widgets/trustee_photo_avatar.dart';
import '../../widgets/ads_box.dart';
import '../../widgets/blurred_dialog.dart';
import '../../widgets/branded_share_card.dart';
import '../../widgets/ads_upload_section.dart';
import '../../widgets/admin_social_settings_view.dart';
import '../../widgets/lazy_paginated_list.dart';
import '../../widgets/member_events_view.dart';
import '../../widgets/samaj_social_feed_view.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/auth_transition_overlay.dart';
import '../../widgets/member_hero_card.dart';
import '../../widgets/profile_photo_picker_dialog.dart';
import '../../widgets/notice_dialogs.dart';
import 'settings_view.dart';
import 'terms_policy_view.dart';

class MemberRoleStyle {
  final String roleTitle;
  final String badgeText;
  final List<Color> gradientColors;
  final Color avatarBgColor;
  final Color avatarTextColor;
  final Color badgeBgColor;
  final Color badgeBorderColor;
  final Color badgeTextColor;
  final Color idColor;
  final Color nameColor;
  final Color subtitleColor;
  final Color accentColor;

  const MemberRoleStyle({
    required this.roleTitle,
    required this.badgeText,
    required this.gradientColors,
    required this.avatarBgColor,
    required this.avatarTextColor,
    required this.badgeBgColor,
    required this.badgeBorderColor,
    required this.badgeTextColor,
    required this.idColor,
    required this.nameColor,
    required this.subtitleColor,
    required this.accentColor,
  });

  factory MemberRoleStyle.fromRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    if (normalized == 'chief_admin' ||
        (normalized.contains('chief') && normalized.contains('admin'))) {
      // Chief Admin: Rich Orange
      return const MemberRoleStyle(
        roleTitle: 'Chief Admin',
        badgeText: 'CHIEF ADMIN',
        gradientColors: [
          Color(0xFF9A3412),
          Color(0xFFEA580C),
          Color(0xFFF97316),
        ],
        avatarBgColor: Color(0x33FFFFFF),
        avatarTextColor: Colors.white,
        badgeBgColor: Colors.white,
        badgeBorderColor: Color(0xFFFED7AA),
        badgeTextColor: Color(0xFFC2410C),
        idColor: Color(0xE6FFFFFF),
        nameColor: Colors.white,
        subtitleColor: Color(0xD1FFFFFF),
        accentColor: Color(0xFFEA580C),
      );
    } else if (normalized.contains('admin')) {
      // Admin: Rich Red
      return const MemberRoleStyle(
        roleTitle: 'Admin',
        badgeText: 'ADMIN',
        gradientColors: [
          Color(0xFF6B0F1A),
          Color(0xFFB91C1C),
          Color(0xFFDC2626),
        ],
        avatarBgColor: Color(0x33FFFFFF),
        avatarTextColor: Colors.white,
        badgeBgColor: Colors.white,
        badgeBorderColor: Color(0xFFFECACA),
        badgeTextColor: Color(0xFFB91C1C),
        idColor: Color(0xE6FFFFFF),
        nameColor: Colors.white,
        subtitleColor: Color(0xD1FFFFFF),
        accentColor: Color(0xFFB91C1C),
      );
    } else if (normalized.contains('trustee')) {
      // Trustee: Rich Red
      return const MemberRoleStyle(
        roleTitle: 'Trustee',
        badgeText: 'TRUSTEE',
        gradientColors: [
          Color(0xFF6B0F1A),
          Color(0xFFB91C1C),
          Color(0xFFDC2626),
        ],
        avatarBgColor: Color(0x33FFFFFF),
        avatarTextColor: Colors.white,
        badgeBgColor: Colors.white,
        badgeBorderColor: Color(0xFFFECACA),
        badgeTextColor: Color(0xFFB91C1C),
        idColor: Color(0xE6FFFFFF),
        nameColor: Colors.white,
        subtitleColor: Color(0xD1FFFFFF),
        accentColor: Color(0xFFB91C1C),
      );
    } else if (normalized.contains('committe') ||
        normalized.contains('committer')) {
      // Committee Member: Rich Green
      return const MemberRoleStyle(
        roleTitle: 'Committee Member',
        badgeText: 'COMMITTEE MEMBER',
        gradientColors: [
          Color(0xFF064E3B),
          Color(0xFF047857),
          Color(0xFF10B981),
        ],
        avatarBgColor: Color(0x33FFFFFF),
        avatarTextColor: Colors.white,
        badgeBgColor: Colors.white,
        badgeBorderColor: Color(0xFFA7F3D0),
        badgeTextColor: Color(0xFF047857),
        idColor: Color(0xE6FFFFFF),
        nameColor: Colors.white,
        subtitleColor: Color(0xD1FFFFFF),
        accentColor: Color(0xFF047857),
      );
    } else {
      // Normal Samaj Member: Royal Blue
      return MemberRoleStyle(
        roleTitle: 'Member',
        badgeText: 'MEMBER',
        gradientColors: [
          Color(0xFF042256),
          Color(0xFF0B3B8C),
          Color(0xFF1565C0),
        ],
        avatarBgColor: Color(0x33FFFFFF),
        avatarTextColor: Colors.white,
        badgeBgColor: Colors.white,
        badgeBorderColor: Color(0xFFBFDBFE),
        badgeTextColor: AppTheme.primaryBlue,
        idColor: Color(0xE6FFFFFF),
        nameColor: Colors.white,
        subtitleColor: Color(0xD1FFFFFF),
        accentColor: AppTheme.primaryBlue,
      );
    }
  }
}

class DashboardScreen extends StatefulWidget {
  final int initialTabIndex;
  final String? highlightNoticeId;
  const DashboardScreen({
    super.key,
    this.initialTabIndex = 0,
    this.highlightNoticeId,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  late int _selectedTab;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  Timer? _liveSyncTimer;
  bool _isRunningLiveTick = false;
  Member? _lastLoggedInUser;

  // Filter & Search states
  String _directorySearch = '';
  String _selectedBloodFilter = 'All';
  String _directorySortBy = 'ID';
  String _businessCategoryFilter = 'All';
  String _businessSearchQuery = '';
  final TextEditingController _businessSearchCtrl = TextEditingController();
  String _matrimonialGenderFilter = 'All';
  bool _isSigningOut = false;
  bool _lastRefreshFailed = false;
  int _selectedCheckInCardIdx = 0;
  Set<String> _readNoticeIds = <String>{};

  static const String _readNoticesPrefKey = 'slps_read_notice_ids';

  Future<void> _loadReadNotices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_readNoticesPrefKey) ?? const [];
      if (mounted) {
        setState(() => _readNoticeIds = saved.toSet());
      }
    } catch (_) {}
  }

  Future<void> _markNoticeRead(String id) async {
    if (id.isEmpty || _readNoticeIds.contains(id)) return;
    setState(() => _readNoticeIds.add(id));
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_readNoticesPrefKey, _readNoticeIds.toList());
    } catch (_) {}
  }

  String _noticeCategoryLabel(AnnouncementItem a) {
    final text = '${a.title} ${a.description}'.toLowerCase();
    if (text.contains('meeting') || text.contains('agm') || text.contains('sabha')) {
      return 'MEETING';
    }
    if (text.contains('event') || text.contains('function') || text.contains('utsav') || text.contains('garba') || text.contains('gathering')) {
      return 'EVENT';
    }
    if (text.contains('cultural') || text.contains('puja') || text.contains('festival') || text.contains('celebration')) {
      return 'CULTURAL';
    }
    return 'GENERAL';
  }

  final List<Map<String, dynamic>> _tabs = [
    {
      'title': 'Overview',
      'icon': Icons.dashboard_outlined,
      'activeIcon': Icons.dashboard,
    },
    {
      'title': 'My Profile',
      'icon': Icons.person_outline,
      'activeIcon': Icons.person,
    },
    {
      'title': 'Family',
      'icon': Icons.family_restroom_outlined,
      'activeIcon': Icons.family_restroom,
    },
    {
      'title': 'Business',
      'icon': Icons.store_outlined,
      'activeIcon': Icons.store,
    },
    {
      'title': 'Job Portal',
      'icon': Icons.work_outline,
      'activeIcon': Icons.work,
    },
    {
      'title': 'Matrimonial',
      'icon': Icons.favorite_border,
      'activeIcon': Icons.favorite,
    },
    {
      'title': 'Members',
      'icon': Icons.people_outline,
      'activeIcon': Icons.people,
    },
    {
      'title': 'Committee',
      'icon': Icons.account_balance_outlined,
      'activeIcon': Icons.account_balance,
    },
    {
      'title': 'Trustees',
      'icon': Icons.stars_outlined,
      'activeIcon': Icons.stars,
    },
    {
      'title': 'Notice Board',
      'icon': Icons.campaign_outlined,
      'activeIcon': Icons.campaign,
    },
    {
      'title': 'Digital ID',
      'icon': Icons.badge_outlined,
      'activeIcon': Icons.badge,
    },
    {
      'title': 'Settings',
      'icon': Icons.settings_outlined,
      'activeIcon': Icons.settings,
    },
    {
      'title': 'Terms & Policy',
      'icon': Icons.policy_outlined,
      'activeIcon': Icons.policy,
    },
    {
      'title': 'Manage Members',
      'icon': Icons.manage_accounts_outlined,
      'activeIcon': Icons.manage_accounts,
    },
    {
      'title': 'Events & Scanner',
      'icon': Icons.event_available_outlined,
      'activeIcon': Icons.event_available,
    },
    {
      'title': 'Approvals',
      'icon': Icons.fact_check_outlined,
      'activeIcon': Icons.fact_check,
    },
    {
      'title': 'Manage Notices',
      'icon': Icons.edit_notifications_outlined,
      'activeIcon': Icons.edit_notifications,
    },
    {
      'title': 'Manage Trustees',
      'icon': Icons.stars_outlined,
      'activeIcon': Icons.stars,
    },
    {
      'title': 'Manage Job Portal',
      'icon': Icons.work_outline,
      'activeIcon': Icons.work,
    },
    {
      'title': 'Manage Matrimonial',
      'icon': Icons.favorite_border,
      'activeIcon': Icons.favorite,
    },
    {
      'title': 'Manage Ads',
      'icon': Icons.ad_units_outlined,
      'activeIcon': Icons.ad_units,
    },
    {
      'title': 'Manage Businesses',
      'icon': Icons.store_outlined,
      'activeIcon': Icons.store,
    },
    {
      'title': 'Social Media (FB & IG)',
      'icon': Icons.hub_outlined,
      'activeIcon': Icons.hub,
    },
    {
      'title': 'Samaj Social',
      'icon': Icons.public_outlined,
      'activeIcon': Icons.public,
    },
    {
      'title': 'Events',
      'icon': Icons.event_outlined,
      'activeIcon': Icons.event,
    },
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex.clamp(0, _tabs.length - 1);
    WidgetsBinding.instance.addObserver(this);
    Repository.instance.addListener(_onRepositoryChanged);
    _loadReadNotices();
    _syncFamilyInBackground();
    Repository.instance.syncMyAttendedEvents();
    FcmService.instance.syncTokenWithBackend();
    DeepLinkService.instance.initialize();
    DeepLinkService.instance.pendingTarget.addListener(_onDeepLinkTarget);
    _liveSyncTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _runLiveSyncTick(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkFirstTimePermissions();
      _runLiveSyncTick(forceFullSync: true);
      AppVersionService.instance.checkForUpdate();
      _onDeepLinkTarget();
    });
  }

  @override
  void dispose() {
    _liveSyncTimer?.cancel();
    _businessSearchCtrl.dispose();
    DeepLinkService.instance.pendingTarget.removeListener(_onDeepLinkTarget);
    Repository.instance.removeListener(_onRepositoryChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _runLiveSyncTick(forceFullSync: true);
      Repository.instance.syncMyAttendedEvents();
      AppVersionService.instance.checkForUpdate();
    }
  }

  void _onDeepLinkTarget() {
    if (!mounted) return;
    final target = DeepLinkService.instance.pendingTarget.value;
    if (target == null) return;
    DeepLinkService.instance.clearPending();

    if (target.type == 'event') {
      final isStaff =
          Repository.instance.isUserAdmin || Repository.instance.isUserCommittee;
      setState(() => _selectedTab = isStaff ? 14 : 24);
    } else if (target.type == 'notice') {
      setState(() => _selectedTab = 9);
      if (target.id.isNotEmpty) {
        final match = Repository.instance.announcements
            .where((a) => a.id == target.id);
        if (match.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              showNoticeDetailDialog(context, match.first);
            }
          });
        }
      }
    } else if (target.type == 'social') {
      setState(() => _selectedTab = 23);
    }
  }

  void _onRepositoryChanged() {
    if (!mounted) return;
    if (_selectedTab >= 13 &&
        _selectedTab != 23 &&
        _selectedTab != 24 &&
        !Repository.instance.isUserAdmin) {
      _selectedTab = 0;
    }
    setState(() {});
  }

  Future<void> _runLiveSyncTick({bool forceFullSync = false}) async {
    if (_isRunningLiveTick || !mounted) return;
    if (!forceFullSync && !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final user = Repository.instance.currentUser;
    if (user == null) return;

    _isRunningLiveTick = true;
    try {
      final result = await Repository.instance.refreshCurrentUserLive();
      if (!mounted) return;

      if (result.verificationChanged && result.verified == false) {
        final latest = Repository.instance.currentUser ?? user;
        final digits = latest.phone.replaceAll(RegExp(r'\D'), '');
        final phone10 = digits.length >= 10
            ? digits.substring(digits.length - 10)
            : digits;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => PendingVerificationScreen(
              pendingMember: latest,
              phone10: phone10,
            ),
          ),
          (route) => false,
        );
        return;
      }

      if (result.roleChanged && result.newRole != null) {
        showGlassAlert(
          context,
          'Your role was updated live to ${result.newRole}!',
        );
      }

      await Repository.instance.syncWithGoogleSheetsIfStale(
        minInterval: const Duration(seconds: 2),
      );
    } finally {
      _isRunningLiveTick = false;
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut) return;
    _liveSyncTimer?.cancel();
    _lastLoggedInUser = Repository.instance.currentUser ?? _lastLoggedInUser;
    setState(() => _isSigningOut = true);

    final nav = Navigator.of(context);
    unawaited(
      FcmService.instance.unregisterCurrentToken().catchError((_) {}),
    );
    final userName = _lastLoggedInUser?.firstName ?? 'Member';
    await Future.wait([
      Repository.instance.logout(),
      AuthTransitionOverlay.playConfirm(
        context,
        title: 'Signed Out Safely',
        subtitle: 'Goodbye, $userName • Closing Session...',
        isSignOut: true,
      ),
    ]);
    if (!mounted) return;
    nav.pushAndRemoveUntil(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => const LoginScreen(),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
          child: child,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _syncFamilyInBackground() async {
    final user = Repository.instance.currentUser;
    if (user == null) return;
    await Repository.instance.syncFamilyMembersFromSheets(
      headMemberId: user.id,
    );
    if (mounted) setState(() {});
  }

  Future<void> _checkFirstTimePermissions() async {
    final prefs = await SharedPreferences.getInstance();
    final hasPrompted = prefs.getBool('slps_permissions_prompted') ?? false;
    if (hasPrompted || !mounted) return;
    await prefs.setBool('slps_permissions_prompted', true);
    try {
      await [
        Permission.notification,
        Permission.camera,
        Permission.photos,
        Permission.storage,
      ].request();
    } catch (_) {}
    await FcmService.instance.requestAndSyncNotificationPermission();
  }

  void _openEventScannerScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const _LiveEventScannerPage()),
    );
  }

  Future<void> _makePhoneCall(String phone) => launchPhoneCall(context, phone);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, _, _) {
        final current = Repository.instance.currentUser;
        if (current != null) {
          _lastLoggedInUser = current;
        }
        final user = current ?? _lastLoggedInUser ?? Repository.demoMember;

        return PopScope(
      canPop: _selectedTab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedTab != 0) {
          setState(() => _selectedTab = 0);
        }
      },
      child: ColoredBox(
        color: AppTheme.paper,
        child: AnimatedOpacity(
          opacity: _isSigningOut ? 0.0 : 1.0,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOutCubic,
          child: AnimatedScale(
            scale: _isSigningOut ? 0.95 : 1.0,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
            child: Scaffold(
              key: _scaffoldKey,
              backgroundColor: AppTheme.paper,
              appBar: PreferredSize(
                preferredSize: const Size.fromHeight(64),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: AppTheme.royalBlueGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.deepNavy.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          if (_selectedTab == 0)
                            IconButton(
                              icon: const Icon(
                                Icons.menu,
                                color: AppTheme.textWhite,
                              ),
                              onPressed: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                              tooltip: 'All Features Menu',
                            )
                          else
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: AppTheme.textWhite,
                              ),
                              onPressed: () => setState(() => _selectedTab = 0),
                              tooltip: 'Back to Dashboard',
                            ),
                          Container(
                            width: 36,
                            height: 36,
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              color: AppTheme.pureWhite,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.skyBlue.withValues(alpha: 0.70),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: Image.asset(
                                'assets/images/logo.webp',
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                  decoration: const BoxDecoration(
                                    gradient: AppTheme.royalBlueGradient,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'SLPS',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 8,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'SLPS VAPI',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.textWhite,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                Text(
                                  _tabs[_selectedTab]['title'],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: const Color(0xFFDBEAFE),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.logout_rounded,
                              size: 20,
                              color: Color(0xFFDBEAFE),
                            ),
                            tooltip: 'Sign Out',
                            onPressed: _handleSignOut,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              drawer: _selectedTab == 0 ? _buildAppDrawer(user) : null,
              body: ReflectiveBlueBackdrop(
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: ResponsiveContentFrame(
                    maxWidth: 960,
                    child: IndexedStack(
                      index: _selectedTab == 0 ? 0 : 1,
                      children: [
                        _buildOverviewTab(user),
                        _selectedTab == 0
                            ? const SizedBox.shrink()
                            : _buildActiveTab(user),
                      ],
                    ),
                  ),
                ),
              ),
              floatingActionButton: _buildQuickScanFab(),
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget? _buildQuickScanFab() {
    if (_selectedTab != 0) return null;
    final canScan =
        Repository.instance.isUserAdmin || Repository.instance.isUserCommittee;
    if (!canScan) return null;

    final activeEvents = Repository.instance.events
        .where((e) => e.status.trim().toLowerCase().contains('active'))
        .toList();
    if (activeEvents.isEmpty) return null;

    final targetEvent = activeEvents.first;
    return FloatingActionButton.extended(
      onPressed: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => EventAttendanceScreen(eventId: targetEvent.id),
          ),
        );
      },
      backgroundColor: AppTheme.primaryBlue,
      foregroundColor: Colors.white,
      elevation: 4,
      icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
      label: Text(
        'Scan Attendance',
        style: GoogleFonts.dmSans(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildBiodataGalleryUploader({
    required BuildContext ctx,
    required String candidateName,
    required List<String> extraPhotos,
    required VoidCallback onChanged,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Additional Photos (${extraPhotos.length})',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  final next = await pickAndAdjustProfilePhoto(
                    ctx,
                    currentPhoto: '',
                    name: candidateName,
                    title: 'Add Biodata Photo',
                    allowRemove: false,
                    isSquare: true,
                    highResolution: true,
                  );
                  if (next != null && next.trim().isNotEmpty) {
                    extraPhotos.add(next.trim());
                    onChanged();
                  }
                },
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 16),
                label: Text(
                  'Add Photo',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (extraPhotos.isEmpty)
            Text(
              'You can upload 2 or more photos for the swipeable profile gallery.',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                color: AppTheme.muted,
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(extraPhotos.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8, top: 4),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        TrusteePhotoAvatar(
                          photo: extraPhotos[i],
                          name: candidateName,
                          width: 60,
                          height: 60,
                          borderRadius: 10,
                          fallbackBgColor: AppTheme.blueTint,
                          fallbackTextColor: AppTheme.royalBlue,
                          circleFallback: false,
                        ),
                        Positioned(
                          right: -6,
                          top: -6,
                          child: InkWell(
                            onTap: () {
                              extraPhotos.removeAt(i);
                              onChanged();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: AppTheme.danger,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActiveTab(Member user) {
    switch (_selectedTab) {
      case 0:
        return _buildOverviewTab(user);
      case 1:
        return _buildProfileTab(user);
      case 2:
        return _buildFamilyTab(user);
      case 3:
        return _buildBusinessTab(user);
      case 4:
        return _buildJobTab(user);
      case 5:
        return _buildMatrimonialTab(user);
      case 6:
        return _buildDirectoryTab();
      case 7:
        return _buildCommitteeTab();
      case 8:
        return _buildTrusteesTab();
      case 9:
        return _buildAnnouncementsTab();
      case 10:
        return _buildIdCardTab(user);
      case 11:
        return SettingsView(
          onOpenTermsPolicy: () => setState(() => _selectedTab = 12),
        );
      case 12:
        return const TermsPolicyView();
      case 13:
        return const AdminManageMembersView();
      case 14:
        return const EventsCardListView(isAdminMode: true);
      case 15:
        return const AdminApprovalsView();
      case 16:
        return const AdminManageNoticesView();
      case 17:
        return const AdminManageTrusteesView();
      case 18:
        return const AdminManageJobsView();
      case 19:
        return const AdminManageMatrimonialView();
      case 20:
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppResponsive.pagePadding(context),
            16,
            AppResponsive.pagePadding(context),
            AppResponsive.scrollBottomPadding(context, extra: 30),
          ),
          child: const AdsUploadSection(),
        );
      case 21:
        return const AdminManageBusinessesView();
      case 22:
        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppResponsive.pagePadding(context),
            16,
            AppResponsive.pagePadding(context),
            AppResponsive.scrollBottomPadding(context, extra: 30),
          ),
          child: const AdminSocialSettingsView(),
        );
      case 23:
        return const SamajSocialFeedView();
      case 24:
        return const MemberEventsView();
      default:
        return _buildOverviewTab(user);
    }
  }

  // ==========================================================
  // SIDE DRAWER WITH ALL 11 FEATURES
  // ==========================================================
  Widget _buildAppDrawer(Member user) {
    final drawerRoleStyle = MemberRoleStyle.fromRole(user.role);
    return Drawer(
      backgroundColor: AppTheme.paper,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                gradient: AppTheme.royalBlueGradient,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.skyBlue.withValues(alpha: 0.75),
                        width: 1.8,
                      ),
                    ),
                    child: ProfileAvatar(
                      photo:
                          Repository.instance.currentFamilyMember?.photo ??
                          user.avatar,
                      name:
                          Repository.instance.currentFamilyMember?.name ??
                          user.fullName,
                      radius: 24,
                      fallbackBgColor: const Color(0xFFDBEAFE),
                      fallbackTextColor: AppTheme.royalNavy,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          Repository.instance.currentFamilyMember?.name ??
                              user.fullName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textWhite,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Repository.instance.currentFamilyMember?.id ??
                              user.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: const Color(0xFFDBEAFE),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          Repository.instance.isFamilyMemberSession
                              ? '${Repository.instance.currentFamilyMember!.relation} • Head: ${user.id}'
                              : '${drawerRoleStyle.roleTitle} • SLPS Vapi',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 10.5,
                            color: const Color(0xFFDBEAFE).withValues(alpha: 0.90),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Tab Navigation List (regular member features 0..12 + Admin Management category)
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (int index = 0; index < 13; index++) ...[
                    if (index > 0)
                      index == 11
                          ? const Divider(height: 12, thickness: 1)
                          : const Divider(height: 1),
                    Builder(
                      builder: (context) {
                        final t = _tabs[index];
                        final isSelected = _selectedTab == index;
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            t['icon'],
                            size: 20,
                            color: isSelected
                                ? AppTheme.greenDark
                                : AppTheme.muted,
                          ),
                          title: Text(
                            t['title'],
                            style: GoogleFonts.dmSans(
                              fontSize: 13.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? AppTheme.greenDark
                                  : AppTheme.ink,
                            ),
                          ),
                          selected: isSelected,
                          selectedTileColor: AppTheme.greenLight,
                          onTap: () {
                            Navigator.of(context).pop();
                            setState(() => _selectedTab = index);
                          },
                        );
                      },
                    ),
                  ],

                  // Admin Management Category (for Admin-role users inside their own dashboard)
                  if (Repository.instance.isUserAdmin) ...[
                    const Divider(height: 16, thickness: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: Row(
                        children: [
                          Text(
                            'MANAGEMENT',
                            style: GoogleFonts.dmSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: AppTheme.gold,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: const Color(0xFFF59E0B),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              'ADMIN',
                              style: GoogleFonts.dmSans(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildManagementDrawerTile(
                      index: 13,
                      title: 'Manage Members',
                      icon: Icons.manage_accounts_outlined,
                      badgeCount: Repository.instance.allMembers.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 14,
                      title: 'Manage Events',
                      icon: Icons.event_available_outlined,
                    ),
                    _buildManagementDrawerTile(
                      index: 15,
                      title: 'Approvals',
                      icon: Icons.fact_check_outlined,
                      badgeCount: Repository.instance.allMembers
                          .where((m) => !m.verified)
                          .length,
                      highlightWarning: true,
                    ),
                    _buildManagementDrawerTile(
                      index: 16,
                      title: 'Manage Notices',
                      icon: Icons.edit_notifications_outlined,
                      badgeCount: Repository.instance.announcements.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 21,
                      title: 'Manage Businesses',
                      icon: Icons.store_outlined,
                      badgeCount: Repository.instance.businesses.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 18,
                      title: 'Manage Job Portal',
                      icon: Icons.work_outline,
                      badgeCount: Repository.instance.jobs.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 19,
                      title: 'Manage Matrimonial',
                      icon: Icons.favorite_border,
                      badgeCount:
                          Repository.instance.matrimonialProfiles.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 20,
                      title: 'Manage Ads',
                      icon: Icons.ad_units_outlined,
                      badgeCount: Repository.instance.activeAds.length,
                    ),
                    _buildManagementDrawerTile(
                      index: 22,
                      title: 'Social Media (FB & IG)',
                      icon: Icons.hub_outlined,
                    ),
                  ],
                ],
              ),
            ),

            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: Icon(
                _selectedTab == 24 ? Icons.event : Icons.event_outlined,
                size: 20,
                color: _selectedTab == 24
                    ? AppTheme.greenDark
                    : AppTheme.muted,
              ),
              title: Text(
                'Events & Check-Ins',
                style: GoogleFonts.dmSans(
                  fontSize: 13.5,
                  fontWeight: _selectedTab == 24
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: _selectedTab == 24
                      ? AppTheme.greenDark
                      : AppTheme.ink,
                ),
              ),
              selected: _selectedTab == 24,
              selectedTileColor: AppTheme.greenLight,
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _selectedTab = 24);
              },
            ),
            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: Icon(
                _selectedTab == 23 ? Icons.public : Icons.public_outlined,
                size: 20,
                color: _selectedTab == 23
                    ? AppTheme.greenDark
                    : AppTheme.muted,
              ),
              title: Text(
                'Samaj Social Feed',
                style: GoogleFonts.dmSans(
                  fontSize: 13.5,
                  fontWeight: _selectedTab == 23
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: _selectedTab == 23
                      ? AppTheme.greenDark
                      : AppTheme.ink,
                ),
              ),
              selected: _selectedTab == 23,
              selectedTileColor: AppTheme.greenLight,
              onTap: () {
                Navigator.of(context).pop();
                setState(() => _selectedTab = 23);
              },
            ),

            // Event Attendance & Scanner (for Committee Members)
            if (Repository.instance.isUserCommittee &&
                !Repository.instance.isUserAdmin) ...[
              const Divider(height: 1),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF3B82F6),
                    width: 1.2,
                  ),
                ),
                child: ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.qr_code_scanner_rounded,
                    color: Color(0xFF1E3A8A),
                    size: 24,
                  ),
                  title: Text(
                    'Event Scanner & Attendance',
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF172554),
                    ),
                  ),
                  subtitle: Text(
                    'Scan member passes for events',
                    style: GoogleFonts.dmSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E40AF),
                    ),
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF1E3A8A),
                  ),
                  onTap: () {
                    Navigator.of(context).pop();
                    _openEventScannerScreen();
                  },
                ),
              ),
            ],

            const Divider(height: 1),
            ListTile(
              leading: Icon(
                Icons.logout,
                color: AppTheme.danger,
                size: 20,
              ),
              title: Text(
                'Sign Out',
                style: GoogleFonts.dmSans(
                  fontSize: 13.5,
                  color: AppTheme.danger,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () {
                _handleSignOut();
              },
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildManagementDrawerTile({
    required int index,
    required String title,
    required IconData icon,
    int? badgeCount,
    bool highlightWarning = false,
  }) {
    final isSelected = _selectedTab == index;
    final showBadge =
        badgeCount != null && (!highlightWarning || badgeCount > 0);
    return ListTile(
      dense: true,
      leading: Icon(
        icon,
        size: 20,
        color: isSelected ? const Color(0xFF92400E) : const Color(0xFFD97706),
      ),
      title: Text(
        title,
        style: GoogleFonts.dmSans(
          fontSize: 13,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          color: AppTheme.ink,
        ),
      ),
      trailing: showBadge
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: highlightWarning
                    ? AppTheme.terracottaLight
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$badgeCount',
                style: GoogleFonts.dmSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: highlightWarning
                      ? AppTheme.terracotta
                      : const Color(0xFF92400E),
                ),
              ),
            )
          : null,
      selected: isSelected,
      selectedTileColor: const Color(0xFFFEF3C7),
      onTap: () {
        Navigator.of(context).pop();
        setState(() => _selectedTab = index);
      },
    );
  }

  // ==========================================================
  // TAB 1: OVERVIEW
  // ==========================================================
  Widget _buildOverviewTab(Member user) {
    final famUser = Repository.instance.currentFamilyMember;
    final roleStyle = MemberRoleStyle.fromRole(
      famUser != null ? famUser.role : user.role,
    );
    final List<Map<String, dynamic>> moduleCards = [
      {
        'title': 'My Profile',
        'subtitle': 'View & edit profile',
        'icon': Icons.person_outline,
        'tabIndex': 1,
      },
      {
        'title': 'Family',
        'subtitle':
            '${Repository.instance.familyMembersForHead(user.id).length} Profiles',
        'icon': Icons.family_restroom_outlined,
        'tabIndex': 2,
      },
      {
        'title': 'Business',
        'subtitle': '${Repository.instance.businesses.length} Listings',
        'icon': Icons.storefront_outlined,
        'tabIndex': 3,
      },
      {
        'title': 'Members',
        'subtitle': '${Repository.instance.allMembers.length} Members',
        'icon': Icons.people_outline,
        'tabIndex': 6,
      },
      {
        'title': 'Jobs',
        'subtitle': '${Repository.instance.jobs.length} Openings',
        'icon': Icons.work_outline,
        'tabIndex': 4,
      },
      {
        'title': 'Matrimonial',
        'subtitle':
            '${Repository.instance.matrimonialProfiles.length} Profiles',
        'icon': Icons.favorite_border,
        'tabIndex': 5,
      },
      {
        'title': 'Committee',
        'subtitle': '${Repository.instance.committee.length} Leaders',
        'icon': Icons.account_balance_outlined,
        'tabIndex': 7,
      },
      {
        'title': 'Trustees',
        'subtitle': '${Repository.instance.trustees.length} Patrons',
        'icon': Icons.stars_outlined,
        'tabIndex': 8,
      },
      {
        'title': 'Notices',
        'subtitle': '${Repository.instance.announcements.length} Circulars',
        'icon': Icons.campaign_outlined,
        'tabIndex': 9,
      },
      {
        'title': 'Digital ID',
        'subtitle': 'Active Pass',
        'icon': Icons.badge_outlined,
        'tabIndex': 10,
      },
    ];

    final pad = AppResponsive.pagePadding(context);
    final scale = AppResponsive.textScale(context);
    final stackCardActions =
        AppResponsive.screenSize(context).width < 390 || scale > 1.18;

    final repo = Repository.instance;
    final bool showAdsBox =
        !repo.isAdminSession &&
        !repo.isChiefAdmin &&
        (famUser != null ||
            (!user.isAdminRole &&
                !user.isTrusteeRole &&
                !user.isChiefAdminMember));
    final activeAds = showAdsBox ? repo.activeAds : const <AdItem>[];

    return RefreshIndicator(
      onRefresh: _refreshDirectoryFromSheets,
      color: AppTheme.royalBlue,
      child: SingleChildScrollView(
        key: const PageStorageKey<String>('dashboard_overview_scroll'),
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
      padding: EdgeInsets.fromLTRB(
        pad,
        pad,
        pad,
        AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_lastRefreshFailed)
            OfflineStatusBanner(
              onRetry: _refreshDirectoryFromSheets,
            ),
          if (showAdsBox && activeAds.isNotEmpty) ...[
            AdsBox(ads: activeAds),
            SizedBox(height: AppResponsive.isCompactPhone(context) ? 12 : 14),
          ],
          // 1. Clickable Member Welcome Card -> Redirects to Profile Section
          MemberHeroCard(
            name:
                Repository.instance.currentFamilyMember?.name ?? user.fullName,
            memberId: Repository.instance.isFamilyMemberSession
                ? '${Repository.instance.currentFamilyMember!.id} • Head: ${user.id}'
                : user.id,
            subtitle: Repository.instance.isFamilyMemberSession
                ? '${Repository.instance.currentFamilyMember!.relation} • ${Repository.instance.currentFamilyMember!.occupation.isNotEmpty ? Repository.instance.currentFamilyMember!.occupation : "Family Member"}'
                : '${user.occupation} • Blood: ${user.bloodGroup}',
            badgeText: famUser != null
                ? (famUser.isCommitteeRole ? 'COMMITTEE MEMBER' : 'FAMILY')
                : (user.isCommitteeRole && user.designation.isNotEmpty
                    ? user.designation.toUpperCase()
                    : roleStyle.badgeText),
            photo:
                Repository.instance.currentFamilyMember?.photo ?? user.avatar,
            roleStyle: roleStyle,
            onTap: () => setState(() => _selectedTab = 1),
          ),
          const SizedBox(height: 16),

          // 2. Committee Attendance Scanner Card (for Committee Members; Admins have Management section below)
          if (Repository.instance.isUserCommittee &&
              !Repository.instance.isUserAdmin) ...[
            GlassCard(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(14),
              borderRadius: 12,
              colorSpec: AppTheme.cardSpecAt(3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E3A8A),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.qr_code_scanner_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Event Attendance Scanner',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.blueTint,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'COMMITTEE',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Scan member passes for event attendance',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppTheme.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!stackCardActions) ...[
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E3A8A),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            minimumSize: const Size(0, 40),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          onPressed: _openEventScannerScreen,
                          child: Text(
                            'Open Scanner',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (stackCardActions) ...[
                    const SizedBox(height: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E3A8A),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      onPressed: _openEventScannerScreen,
                      child: Text(
                        'Open Scanner',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // 3-7. Card-Based Modules Grid
          LayoutBuilder(
            builder: (ctx, box) {
              final cols = AppResponsive.gridColumns(
                box.maxWidth,
                phone: 2,
                tablet: 3,
                wide: 4,
              );
              final extent = (132.0 * scale).clamp(128.0, 185.0);
              final rows = <Widget>[];
              for (var i = 0; i < moduleCards.length; i += cols) {
                if (i > 0) rows.add(const SizedBox(height: 12));
                final rowChildren = <Widget>[];
                for (var c = 0; c < cols; c++) {
                  if (c > 0) rowChildren.add(const SizedBox(width: 12));
                  final idx = i + c;
                  if (idx < moduleCards.length) {
                    final item = moduleCards[idx];
                    rowChildren.add(
                      Expanded(
                        child: SizedBox(
                          height: extent,
                          child: _buildDashboardModuleCard(
                            title: item['title'] as String,
                            subtitle: item['subtitle'] as String,
                            icon: item['icon'] as IconData,
                            colorSpec: AppTheme.cardSpecAt(idx),
                            onTap: () => setState(
                              () => _selectedTab = item['tabIndex'] as int,
                            ),
                          ),
                        ),
                      ),
                    );
                  } else {
                    rowChildren.add(const Expanded(child: SizedBox.shrink()));
                  }
                }
                rows.add(Row(children: rowChildren));
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: rows,
              );
            },
          ),
          // 4. Upcoming Events Card (tappable for full info & description)
          Builder(
            builder: (context) {
              final upcomingEvents = repo.events
                  .where((e) => e.status.trim().toLowerCase() != 'completed')
                  .toList();
              final ongoingUnchecked = upcomingEvents.where((e) {
                final st = e.status.trim().toLowerCase();
                final isOngoing =
                    st.contains('active') ||
                    st.contains('ongoing') ||
                    st.contains('live');
                final alreadyCheckedIn = repo.myAttendedEvents.any(
                  (a) => a.eventId.trim() == e.id.trim(),
                );
                return isOngoing && !alreadyCheckedIn;
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (upcomingEvents.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildUpcomingEventsOverviewCard(
                      upcomingEvents,
                      repo.myAttendedEvents,
                    ),
                  ],
                  if (repo.myAttendedEvents.isNotEmpty ||
                      ongoingUnchecked.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _buildMyAttendedEventsCard(
                      repo.myAttendedEvents,
                      ongoingEvents: ongoingUnchecked,
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 22),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Membership ID: ${user.id} • SLPS Vapi',
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted.withValues(alpha: 0.85),
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Version ${AppVersionService.displayVersion}',
                  style: GoogleFonts.dmSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.muted.withValues(alpha: 0.72),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
      ),
    );
  }


  // ==========================================================
  // TAB 2: MY PROFILE
  // ==========================================================
  // ==========================================================
  // TAB 2: MY PROFILE & PROFILE ACTIVITIES
  // ==========================================================
  static const List<String> _kRelationOptions = [
    'Spouse',
    'Son',
    'Daughter',
    'Father',
    'Mother',
    'Brother',
    'Sister',
    'Grandfather',
    'Grandmother',
    'Father-in-law',
    'Mother-in-law',
    'Uncle',
    'Aunt',
    'Nephew',
    'Niece',
    'Cousin',
    'Other',
  ];

  static const List<String> _kGenderOptions = ['Male', 'Female', 'Other'];
  static const List<String> _kMaritalOptions = [
    'Single',
    'Married',
    'Divorced',
    'Widowed',
  ];
  static const List<String> _kBloodOptions = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];
  static const List<String> _kBusinessCategories = [
    'Textile',
    'IT & Software',
    'Manufacturing',
    'Food & Restaurant',
    'Real Estate',
    'Agriculture',
    'Retail & Trading',
    'Healthcare',
    'Education',
    'Other',
  ];

  Future<void> _selectDate(
    BuildContext ctx,
    TextEditingController controller, {
    String? initialDateStr,
  }) async {
    final raw = (initialDateStr ?? controller.text).trim();
    final initial = parseFlexibleDate(raw) ?? DateTime(2000, 1, 1);
    final picked = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: AppTheme.greenDark,
              onPrimary: Colors.white,
              surface: AppTheme.paper,
              onSurface: AppTheme.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      controller.text = formatDmyDate(picked);
    }
  }

  Widget _buildDateInputField({
    required BuildContext ctx,
    required TextEditingController controller,
    required String label,
    required VoidCallback onDatePicked,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: const [DobInputFormatter()],
      decoration: InputDecoration(
        labelText: label,
        hintText: 'DD-MM-YYYY',
        isDense: true,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          tooltip: 'Pick $label',
          onPressed: () async {
            await _selectDate(ctx, controller, initialDateStr: controller.text);
            onDatePicked();
          },
        ),
      ),
    );
  }


  Widget _buildDialogSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Row(
        children: [
          Container(width: 3, height: 14, color: AppTheme.greenDark),
          const SizedBox(width: 6),
          Text(
            title,
            style: GoogleFonts.dmSans(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.greenDark,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }


  bool _isUserOwnedBusiness(BusinessItem b, Member user) {
    final fam = Repository.instance.currentFamilyMember;
    if (fam != null) {
      return b.listedByFamilyId.isNotEmpty &&
          b.listedByFamilyId.toUpperCase() == fam.id.toUpperCase();
    }
    if (b.isOwn) return true;
    if (b.ownerMemberId.isNotEmpty && b.ownerMemberId == user.id) return true;
    final cleanBPhone = b.phone.replaceAll(RegExp(r'\D'), '');
    final cleanUPhone = user.phone.replaceAll(RegExp(r'\D'), '');
    if (cleanBPhone.isNotEmpty &&
        cleanUPhone.isNotEmpty &&
        cleanBPhone == cleanUPhone) {
      return true;
    }
    if (user.email.isNotEmpty &&
        b.email.isNotEmpty &&
        b.email.trim().toLowerCase() == user.email.trim().toLowerCase()) {
      return true;
    }
    return false;
  }

  bool _isUserOwnedJob(JobProfile j, Member user) {
    final fam = Repository.instance.currentFamilyMember;
    if (fam != null) {
      return j.listedByFamilyId.isNotEmpty &&
          j.listedByFamilyId.toUpperCase() == fam.id.toUpperCase();
    }
    if (j.isOwn) return true;
    if (j.ownerMemberId.isNotEmpty && j.ownerMemberId == user.id) return true;
    final cleanJPhone = j.phone.replaceAll(RegExp(r'\D'), '');
    final cleanUPhone = user.phone.replaceAll(RegExp(r'\D'), '');
    if (cleanJPhone.isNotEmpty &&
        cleanUPhone.isNotEmpty &&
        cleanJPhone == cleanUPhone) {
      return true;
    }
    if (user.email.isNotEmpty &&
        j.email.isNotEmpty &&
        j.email.trim().toLowerCase() == user.email.trim().toLowerCase()) {
      return true;
    }
    return false;
  }

  bool _isUserOwnedMatrimonial(MatrimonialProfile m, Member user) {
    final fam = Repository.instance.currentFamilyMember;
    if (fam != null) {
      return m.listedByFamilyId.isNotEmpty &&
          m.listedByFamilyId.trim().toUpperCase() ==
              fam.id.trim().toUpperCase();
    }
    if (m.ownerMemberId.trim().isNotEmpty) {
      return m.ownerMemberId.trim().toUpperCase() ==
          user.id.trim().toUpperCase();
    }
    if (m.isOwn) return true;
    return m.name.trim().toLowerCase() == user.fullName.trim().toLowerCase();
  }

  Widget _buildProfileTab(Member user) {
    final famUser = Repository.instance.currentFamilyMember;
    final isFamSession = famUser != null;
    final family = Repository.instance.familyMembersForHead(user.id);
    final myBiz = Repository.instance.businesses
        .where((b) => _isUserOwnedBusiness(b, user))
        .toList();
    final myJob = Repository.instance.jobs
        .where((j) => _isUserOwnedJob(j, user))
        .firstOrNull;
    final myMat = Repository.instance.matrimonialProfiles
        .where((m) => _isUserOwnedMatrimonial(m, user))
        .firstOrNull;

    final pad = AppResponsive.pagePadding(context);

    return RefreshIndicator(
      onRefresh: _refreshDirectoryFromSheets,
      color: AppTheme.royalBlue,
      child: SingleChildScrollView(
        key: const PageStorageKey<String>('dashboard_profile_scroll'),
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(
          pad,
          pad,
          pad,
          AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Builder(
            builder: (context) {
              final profileRoleStyle = MemberRoleStyle.fromRole(
                isFamSession
                    ? famUser.role
                    : (user.isChiefAdminMember ? 'chief_admin' : user.role),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MemberHeroCard(
                    name: isFamSession ? famUser.name : user.fullName,
                    memberId: isFamSession
                        ? 'Family ID: ${famUser.id}'
                        : 'Membership ID: ${user.id}',
                    subtitle: isFamSession
                        ? '${famUser.relation} • Head: ${user.fullName}'
                        : '${user.occupation.isNotEmpty ? user.occupation : user.role} • ${user.bloodGroup.isNotEmpty ? "Blood: ${user.bloodGroup}" : user.membershipType}',
                    badgeText: isFamSession
                        ? (famUser.isCommitteeRole ? 'COMMITTEE MEMBER' : 'FAMILY')
                        : (user.isCommitteeRole && user.designation.isNotEmpty
                            ? user.designation.toUpperCase()
                            : profileRoleStyle.badgeText),
                    photo: isFamSession ? famUser.photo : user.avatar,
                    roleStyle: profileRoleStyle,
                  ),
                  const SizedBox(height: 12),
                  if (isFamSession)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_outline_rounded,
                            size: 15,
                            color: profileRoleStyle.accentColor,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Personal Profile Locked • Contact your Family Head or Admin to update',
                              style: GoogleFonts.dmSans(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _openEditProfileDialog(user),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: const Text('Edit Member Profile'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: profileRoleStyle.accentColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final nextPhoto = await pickAndAdjustProfilePhoto(
                              context,
                              currentPhoto: user.avatar,
                              name: user.fullName,
                              title: 'Update Profile Photo',
                            );
                            if (nextPhoto == null || !mounted) return;
                            final messenger = ScaffoldMessenger.of(this.context);
                            final res = await Repository.instance
                                .updateMemberAvatar(
                              memberId: user.id,
                              avatarDataUri: nextPhoto,
                            );
                            if (!mounted) return;
                            setState(() {});
                            showGlassAlertWithMessenger(
                              messenger,
                              res['message']?.toString() ??
                                  (res['success'] == true
                                      ? 'Profile photo updated!'
                                      : 'Failed to update photo.'),
                              isError: res['success'] != true,
                            );
                          },
                          icon: const Icon(Icons.camera_alt_outlined, size: 15),
                          label: const Text('Update Photo'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: profileRoleStyle.accentColor,
                            side: BorderSide(
                              color: profileRoleStyle.accentColor
                                  .withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          _buildProfileSectionCard(
            title: 'Personal & Demographic Info',
            rows: isFamSession
                ? [
                    {
                      'label': 'Relation to Head',
                      'value': famUser.relation.isNotEmpty
                          ? famUser.relation
                          : 'N/A',
                    },
                    {
                      'label': 'Date of Birth',
                      'value': famUser.dob.isNotEmpty
                          ? formatDisplayDob(famUser.dob)
                          : 'N/A',
                    },
                    {
                      'label': 'Gender',
                      'value': famUser.gender.isNotEmpty
                          ? famUser.gender
                          : 'N/A',
                    },
                    {
                      'label': 'Marital Status',
                      'value': famUser.maritalStatus.isNotEmpty
                          ? famUser.maritalStatus
                          : 'N/A',
                    },
                    {
                      'label': 'Blood Group',
                      'value': famUser.bloodGroup.isNotEmpty
                          ? famUser.bloodGroup
                          : 'N/A',
                    },
                    if (famUser.maternalSurname.isNotEmpty)
                      {
                        'label': 'Maternal Surname (Mosal)',
                        'value': famUser.maternalSurname,
                      },
                  ]
                : [
                    {
                      'label': 'Date of Birth',
                      'value': user.dateOfBirth.isNotEmpty
                          ? formatDisplayDob(user.dateOfBirth)
                          : 'N/A',
                    },
                    {'label': 'Gender', 'value': user.gender},
                    {
                      'label': 'Marital Status',
                      'value': user.maritalStatus.isNotEmpty
                          ? user.maritalStatus
                          : 'N/A',
                    },
                    {
                      'label': 'Blood Group',
                      'value': user.bloodGroup.isNotEmpty
                          ? user.bloodGroup
                          : 'N/A',
                    },
                  ],
          ),
          const SizedBox(height: 12),

          _buildProfileSectionCard(
            title: 'Education & Career',
            rows: isFamSession
                ? [
                    {
                      'label': 'Highest Qualification',
                      'value': famUser.qualification.isNotEmpty
                          ? famUser.qualification
                          : 'N/A',
                    },
                    {
                      'label': 'Current Occupation',
                      'value': famUser.occupation.isNotEmpty
                          ? famUser.occupation
                          : 'N/A',
                    },
                  ]
                : [
                    {
                      'label': 'Highest Qualification',
                      'value': user.qualification.isNotEmpty
                          ? user.qualification
                          : 'N/A',
                    },
                    {
                      'label': 'Current Occupation',
                      'value': user.occupation.isNotEmpty
                          ? user.occupation
                          : 'N/A',
                    },
                  ],
          ),
          const SizedBox(height: 12),

          _buildProfileSectionCard(
            title: 'Permanent Address & Contact',
            rows: isFamSession
                ? [
                    {
                      'label': 'Permanent Residence',
                      'value': user.permanentAddress.fullAddress.isNotEmpty
                          ? user.permanentAddress.fullAddress
                          : 'N/A',
                    },
                    {
                      'label': 'Contact Phone',
                      'value': famUser.phone.isNotEmpty
                          ? famUser.phone
                          : user.phone,
                    },
                    {
                      'label': 'Email Address',
                      'value': famUser.email.isNotEmpty
                          ? famUser.email
                          : (user.email.isNotEmpty ? user.email : 'N/A'),
                    },
                  ]
                : [
                    {
                      'label': 'Permanent Residence',
                      'value': user.permanentAddress.fullAddress.isNotEmpty
                          ? user.permanentAddress.fullAddress
                          : 'N/A',
                    },
                    {'label': 'Contact Phone', 'value': user.phone},
                    {'label': 'Email Address', 'value': user.email},
                  ],
          ),
          const SizedBox(height: 12),

          _buildProfileSectionCard(
            title: 'Native Roots & Heritage',
            rows: [
              {
                'label': 'Native Village / Place',
                'value': isFamSession
                    ? (famUser.nativePlace.isNotEmpty
                          ? famUser.nativePlace
                          : (user.nativePlace.isNotEmpty
                                ? user.nativePlace
                                : 'N/A'))
                    : (user.nativePlace.isNotEmpty ? user.nativePlace : 'N/A'),
              },
              {
                'label': 'Native Address',
                'value': user.nativeAddress.fullAddress.isNotEmpty
                    ? user.nativeAddress.fullAddress
                    : 'N/A',
              },
            ],
          ),
          const SizedBox(height: 16),

          // Family Members Section inside Profile Tab
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Family Members (${family.length})',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (!isFamSession)
                        ElevatedButton.icon(
                          onPressed: () => _openAddFamilyMemberDialog(user),
                          icon: const Icon(Icons.add, size: 14),
                          label: const Text('Add Member'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 38),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (family.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No family members registered yet.',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  )
                else
                  ...family.map(
                    (f) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.paper,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => ProfileQrPassDialog.showForFamilyMember(
                          context,
                          familyMember: f,
                          familyHead: user,
                          onEdit: isFamSession
                              ? null
                              : () => _openEditFamilyMemberDialog(f, user),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              ProfileAvatar(
                                photo: f.photo,
                                name: f.name,
                                radius: 17,
                                fallbackBgColor: AppTheme.greenLight,
                                fallbackTextColor: AppTheme.greenDark,
                                showEditBadge: !isFamSession,
                                onTap: isFamSession
                                    ? null
                                    : () async {
                                        final nextPhoto =
                                            await pickAndAdjustProfilePhoto(
                                              context,
                                              currentPhoto: f.photo,
                                              name: f.name,
                                              title:
                                                  'Update Family Member Photo',
                                            );
                                        if (nextPhoto == null || !mounted) {
                                          return;
                                        }
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        await Repository.instance
                                            .updateFamilyMember(
                                              f.copyWith(photo: nextPhoto),
                                            );
                                        if (!mounted) return;
                                        setState(() {});
                                        showGlassAlertWithMessenger(
                                          messenger,
                                          nextPhoto.isEmpty
                                              ? 'Photo removed for ${f.name}.'
                                              : 'Photo updated for ${f.name}!',
                                        );
                                      },
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      f.name,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    Text(
                                      '${f.relation} • Blood: ${f.bloodGroup} • ${f.occupation.isNotEmpty ? f.occupation : "N/A"}',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 11,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 18,
                                  color: AppTheme.greenDark,
                                ),
                                tooltip: 'View Info & QR',
                                onPressed: () =>
                                    ProfileQrPassDialog.showForFamilyMember(
                                      context,
                                      familyMember: f,
                                      familyHead: user,
                                      onEdit: isFamSession
                                          ? null
                                          : () => _openEditFamilyMemberDialog(
                                              f,
                                              user,
                                            ),
                                    ),
                              ),
                              if (!isFamSession) ...[
                                IconButton(
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                    color: AppTheme.greenDark,
                                  ),
                                  tooltip: 'Edit Member',
                                  onPressed: () =>
                                      _openEditFamilyMemberDialog(f, user),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 17,
                                    color: AppTheme.terracotta,
                                  ),
                                  tooltip: 'Remove Member',
                                  onPressed: () =>
                                      _confirmDeleteFamilyMember(f),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // My Registered Businesses Section inside Profile Tab
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'My Registered Businesses (${myBiz.length})',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppTheme.ink,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _openAddBusinessDialog(user),
                        icon: const Icon(Icons.add_business_outlined, size: 14),
                        label: const Text('Register Business'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 38),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (myBiz.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No business listings registered under your account.',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  )
                else
                  ...myBiz.map(
                    (b) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.paper,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        b.name,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.greenLight,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: Text(
                                        b.category,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.greenDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${b.address}, ${b.city} • Phone: ${b.phone}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 17,
                              color: AppTheme.greenDark,
                            ),
                            tooltip: 'Edit Business',
                            onPressed: () => _openEditBusinessDialog(b, user),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.delete_outline,
                              size: 17,
                              color: AppTheme.terracotta,
                            ),
                            tooltip: 'Delete Business',
                            onPressed: () => _confirmDeleteBusiness(b, user),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // My Career / Job Profile Section inside Profile Tab
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'My Career & Talent Profile',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (myJob == null)
                        ElevatedButton.icon(
                          onPressed: () => _openPostJobDialog(user),
                          icon: const Icon(Icons.work_outline, size: 14),
                          label: const Text('Post Career Profile'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 38),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (myJob == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No career or job profile published yet. Post your profile to showcase opportunities to the community.',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${myJob.position} • ${myJob.company}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.ink,
                                ),
                              ),
                              Text(
                                '${myJob.qualification} • ${myJob.experience} • CTC: ₹${(myJob.salary / 100000).toStringAsFixed(1)} LPA',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 17,
                            color: AppTheme.greenDark,
                          ),
                          tooltip: 'Edit Career Profile',
                          onPressed: () => _openEditJobDialog(myJob, user),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: AppTheme.terracotta,
                          ),
                          tooltip: 'Delete Career Profile',
                          onPressed: () => _confirmDeleteJob(myJob, user),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // My Matrimonial Profile Section inside Profile Tab
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'My Matrimonial Profile',
                        style: GoogleFonts.dmSans(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppTheme.ink,
                        ),
                      ),
                      if (myMat == null)
                        ElevatedButton.icon(
                          onPressed: () => _openRegisterMatrimonialDialog(user),
                          icon: const Icon(Icons.favorite_border, size: 14),
                          label: const Text('Register Biodata'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 38),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (myMat == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No matrimonial biodata registered under your account.',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${myMat.name} (${myMat.gender})',
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.ink,
                                ),
                              ),
                              Text(
                                '${myMat.height} • ${myMat.qualification} • ${myMat.occupation}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.visibility_outlined,
                            size: 17,
                            color: AppTheme.greenDark,
                          ),
                          tooltip: 'View Biodata',
                          onPressed: () => _showBiodataDialog(myMat),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 17,
                            color: AppTheme.greenDark,
                          ),
                          tooltip: 'Edit Biodata',
                          onPressed: () =>
                              _openEditMatrimonialDialog(myMat, user),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            size: 17,
                            color: AppTheme.terracotta,
                          ),
                          tooltip: 'Delete Biodata',
                          onPressed: () =>
                              _confirmDeleteMatrimonial(myMat, user),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
      ),
    );
  }


  void _openEditProfileDialog(Member user) {
    if (Repository.instance.isFamilyMemberSession) {
      showGlassAlert(
        context,
        'Family member profiles are locked and cannot be edited.',
        isError: true,
      );
      return;
    }
    final fName = TextEditingController(text: user.firstName);
    final mName = TextEditingController(text: user.middleName);
    final lName = TextEditingController(text: user.lastName);
    final dob = TextEditingController(text: formatDisplayDob(user.dateOfBirth));
    final phone = TextEditingController(text: user.phone);
    final email = TextEditingController(text: user.email);
    final occ = TextEditingController(text: user.occupation);
    final qual = TextEditingController(text: user.qualification);
    final native = TextEditingController(text: user.nativePlace);

    // Address controllers
    final permHouse = TextEditingController(text: user.permanentAddress.house);
    final permStreet = TextEditingController(
      text: user.permanentAddress.street,
    );
    final permCity = TextEditingController(text: user.permanentAddress.city);
    final permDistrict = TextEditingController(
      text: user.permanentAddress.district,
    );
    final permState = TextEditingController(text: user.permanentAddress.state);
    final permPin = TextEditingController(text: user.permanentAddress.pincode);

    final natHouse = TextEditingController(text: user.nativeAddress.house);
    final natStreet = TextEditingController(text: user.nativeAddress.street);
    final natCity = TextEditingController(text: user.nativeAddress.city);
    final natDistrict = TextEditingController(
      text: user.nativeAddress.district,
    );
    final natState = TextEditingController(text: user.nativeAddress.state);
    final natPin = TextEditingController(text: user.nativeAddress.pincode);

    String selGender = _kGenderOptions.contains(user.gender)
        ? user.gender
        : 'Male';
    String? selMarital = _kMaritalOptions.contains(user.maritalStatus)
        ? user.maritalStatus
        : null;
    String? selBlood = _kBloodOptions.contains(user.bloodGroup)
        ? user.bloodGroup
        : null;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Row(
            children: [
              Icon(
                Icons.manage_accounts_outlined,
                color: AppTheme.greenDark,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Edit Complete Profile',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 500),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDialogSectionHeader('Personal Information'),
                  TextField(
                    controller: fName,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [FirstLetterUpperCaseFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'First Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: mName,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [FirstLetterUpperCaseFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Middle Name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: lName,
                    textCapitalization: TextCapitalization.words,
                    inputFormatters: const [FirstLetterUpperCaseFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Last Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildDateInputField(
                    ctx: ctx,
                    controller: dob,
                    label: 'Date of Birth',
                    onDatePicked: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 8),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selGender,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kGenderOptions
                          .map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(
                                g,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selGender = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selMarital,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Marital Status',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kMaritalOptions
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                m,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selMarital = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selBlood,
                    isExpanded: true,
                    hint: Text(
                      'Select Blood Group',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Blood Group',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kBloodOptions
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(
                              b,
                              style: GoogleFonts.dmSans(fontSize: 12.5),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      setDialogState(() => selBlood = val);
                    },
                  ),

                  _buildDialogSectionHeader('Contact & Career Details'),
                  TextField(
                    controller: phone,
                    decoration: const InputDecoration(
                      labelText: 'Mobile Phone *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: email,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: qual,
                    decoration: const InputDecoration(
                      labelText: 'Highest Qualification',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: occ,
                    decoration: const InputDecoration(
                      labelText: 'Occupation / Profession',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  _buildDialogSectionHeader('Permanent Residence Address'),
                  TextField(
                    controller: permHouse,
                    minLines: 1,
                    maxLines: 3,
                    keyboardType: TextInputType.multiline,
                    decoration: const InputDecoration(
                      labelText: 'Flat / House / Society No.',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: permStreet,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    decoration: const InputDecoration(
                      labelText: 'Street / Area / Landmark / Full Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: permCity,
                      decoration: const InputDecoration(
                        labelText: 'City *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: permDistrict,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: permState,
                      decoration: const InputDecoration(
                        labelText: 'State',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: permPin,
                      decoration: const InputDecoration(
                        labelText: 'Pincode',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),

                  _buildDialogSectionHeader('Native Heritage & Roots'),
                  TextField(
                    controller: native,
                    decoration: const InputDecoration(
                      labelText: 'Native Place / Village *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: natStreet,
                    minLines: 1,
                    maxLines: 3,
                    keyboardType: TextInputType.multiline,
                    decoration: const InputDecoration(
                      labelText: 'Native Street / Chowk / Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: natDistrict,
                      decoration: const InputDecoration(
                        labelText: 'Native District',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: natState,
                      decoration: const InputDecoration(
                        labelText: 'Native State',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (fName.text.trim().isEmpty || lName.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter at least First and Last name.',
                    isError: true,
                  );
                  return;
                }
                String normalizedDob = '';
                if (dob.text.trim().isNotEmpty) {
                  final parsed = parseFlexibleDate(dob.text.trim());
                  if (parsed == null) {
                    showGlassAlert(
                      context,
                      'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).',
                      isError: true,
                    );
                    return;
                  }
                  normalizedDob = formatIsoDate(parsed);
                }
                final updated = user.copyWith(
                  firstName: fName.text.trim(),
                  middleName: mName.text.trim(),
                  lastName: lName.text.trim(),
                  role: user.role,
                  dateOfBirth: normalizedDob,
                  gender: selGender,
                  maritalStatus: selMarital ?? '',
                  bloodGroup: selBlood ?? '',
                  phone: phone.text.trim(),
                  email: email.text.trim(),
                  qualification: qual.text.trim(),
                  occupation: occ.text.trim(),
                  nativePlace: native.text.trim(),
                  permanentAddress: Address(
                    house: permHouse.text.trim(),
                    street: permStreet.text.trim(),
                    city: permCity.text.trim(),
                    district: permDistrict.text.trim(),
                    state: permState.text.trim(),
                    pincode: permPin.text.trim(),
                  ),
                  nativeAddress: Address(
                    house: natHouse.text.trim(),
                    street: natStreet.text.trim(),
                    city: natCity.text.trim().isNotEmpty
                        ? natCity.text.trim()
                        : native.text.trim(),
                    district: natDistrict.text.trim(),
                    state: natState.text.trim(),
                    pincode: natPin.text.trim(),
                  ),
                );

                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                final res = await Repository.instance.updateCurrentUser(
                  updated,
                );
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                if (res['success'] == true) {
                  showGlassAlertWithMessenger(
                    messenger,
                    'Profile details updated successfully!',
                  );
                } else {
                  showGlassAlertWithMessenger(
                    messenger,
                    res['message']?.toString() ??
                        'Saved locally, but failed to sync with server.',
                    isError: true,
                  );
                }
              },
              child: const Text('Save Details'),
            ),
          ],
        ),
      ),
    );
  }


  // ==========================================================
  // TAB 3: FAMILY MEMBERS
  // ==========================================================
  Widget _buildFamilyTab(Member user) {
    final isFamSession = Repository.instance.isFamilyMemberSession;
    final family = Repository.instance.familyMembersForHead(user.id);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Family Profiles (${family.length})',
                          style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          'Tap any profile card to view details & QR code',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!isFamSession) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _openAddFamilyMemberDialog(user),
                      icon: const Icon(
                        Icons.person_add_alt_1_outlined,
                        size: 15,
                      ),
                      label: const Text('Create Profile'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (isFamSession) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 14,
                        color: AppTheme.greenDark,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Family ID (${Repository.instance.currentFamilyMember?.id ?? ''}) is locked. Tap any card to view QR & share.',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              AppResponsive.pagePadding(context),
              16,
              AppResponsive.pagePadding(context),
              AppResponsive.scrollBottomPadding(context, extra: 20),
            ),
            children: [
              // Family Head Primary Profile Card
              MemberHeroCard(
                name: user.fullName,
                memberId: user.id,
                subtitle: 'Family Head • Blood: ${user.bloodGroup}',
                badgeText: 'FAMILY HEAD',
                photo: user.avatar,
                roleStyle: MemberRoleStyle.fromRole(
                  user.isChiefAdminMember ? 'chief_admin' : user.role,
                ),
                onTap: () =>
                    ProfileQrPassDialog.showForMember(context, member: user),
              ),
              const SizedBox(height: 12),
              if (family.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceWhite,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.family_restroom_outlined,
                        size: 40,
                        color: AppTheme.muted.withOpacity(0.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No Family Member Profiles Yet',
                        style: GoogleFonts.dmSans(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tap "Create Profile" above to add family members and generate their individual QR cards.',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                ...family.map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassCard(
                      borderRadius: 16,
                      enableBlur: false,
                      tintColor: AppTheme.surfaceWhite,
                      opacity: 0.96,
                      borderColor: AppTheme.royalBlue.withValues(alpha: 0.22),
                      cornerWaveColor: AppTheme.royalBlue,
                      padding: const EdgeInsets.all(15),
                      onTap: () => ProfileQrPassDialog.showForFamilyMember(
                        context,
                        familyMember: f,
                        familyHead: user,
                        onEdit: isFamSession
                            ? null
                            : () => _openEditFamilyMemberDialog(f, user),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.royalBlue
                                        .withValues(alpha: 0.28),
                                    width: 1.5,
                                  ),
                                ),
                                child: ProfileAvatar(
                                  photo: f.photo,
                                  name: f.name,
                                  radius: 24,
                                  fallbackBgColor: AppTheme.blueTint,
                                  fallbackTextColor: AppTheme.royalBlue,
                                  showEditBadge: !isFamSession,
                                  onTap: isFamSession
                                      ? null
                                      : () async {
                                          final nextPhoto =
                                              await pickAndAdjustProfilePhoto(
                                            context,
                                            currentPhoto: f.photo,
                                            name: f.name,
                                            title: 'Update Family Member Photo',
                                          );
                                          if (nextPhoto == null || !mounted) {
                                            return;
                                          }
                                          final messenger =
                                              ScaffoldMessenger.of(context);
                                          await Repository.instance
                                              .updateFamilyMember(
                                            f.copyWith(photo: nextPhoto),
                                          );
                                          if (!mounted) return;
                                          setState(() {});
                                          showGlassAlertWithMessenger(
                                            messenger,
                                            nextPhoto.isEmpty
                                                ? 'Photo removed for ${f.name}.'
                                                : 'Photo updated for ${f.name}!',
                                          );
                                        },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      f.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 5,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.blueTint,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            border: Border.all(
                                              color: AppTheme.royalBlue
                                                  .withValues(alpha: 0.25),
                                            ),
                                          ),
                                          child: Text(
                                            f.relation.toUpperCase(),
                                            style: GoogleFonts.dmSans(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.royalBlue,
                                              letterSpacing: 0.4,
                                            ),
                                          ),
                                        ),
                                        if (f.bloodGroup.isNotEmpty)
                                          Text(
                                            'Blood: ${f.bloodGroup}',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 11.5,
                                              color: AppTheme.muted,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        Text(
                                          '• ${f.gender}',
                                          style: GoogleFonts.dmSans(
                                            fontSize: 11.5,
                                            color: AppTheme.muted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: AppTheme.royalBlueGradient,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.qr_code_2_rounded,
                                                size: 13,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'QR Pass',
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                              Text(
                                'Profile ID: ${f.id}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Occupation: ${f.occupation.isNotEmpty ? f.occupation : "None"}',
                                style: GoogleFonts.dmSans(
                                  fontSize: 11.5,
                                  color: AppTheme.muted,
                                ),
                              ),
                              Text(
                                [
                                  'DOB: ${f.dob.isNotEmpty ? formatDisplayDob(f.dob) : "N/A"}',
                                  if (f.maritalStatus.isNotEmpty)
                                    'Status: ${f.maritalStatus}',
                                ].join(' • '),
                                style: GoogleFonts.dmSans(
                                  fontSize: 11.5,
                                  color: AppTheme.muted,
                                ),
                              ),
                              if (f.phone.isNotEmpty)
                                Text(
                                  'Phone: ${f.phone}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11.5,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              if (f.maternalSurname.isNotEmpty)
                                Text(
                                  'Maternal Surname (Mosal): ${f.maternalSurname}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11.5,
                                    color: AppTheme.muted,
                                  ),
                                ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Text(
                                      'Tap card for Info & QR',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.greenDark,
                                      ),
                                    ),
                                    if (!isFamSession)
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _openEditFamilyMemberDialog(
                                                  f,
                                                  user,
                                                ),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                              size: 13,
                                            ),
                                            label: const Text('Edit'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AppTheme.greenDark,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                            ),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _confirmDeleteFamilyMember(f),
                                            icon: Icon(
                                              Icons.delete_outline,
                                              size: 13,
                                              color: AppTheme.terracotta,
                                            ),
                                            label: Text(
                                              'Remove',
                                              style: TextStyle(
                                                color: AppTheme.terracotta,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              side: BorderSide(
                                                color: AppTheme.terracotta,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 6,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
          ),
        ),
      ],
    );
  }

  void _openAddFamilyMemberDialog(Member user) {
    final nameCtrl = TextEditingController();
    final dobCtrl = TextEditingController();
    final occCtrl = TextEditingController();
    final qualCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final maternalCtrl = TextEditingController();

    String selectedRelation = 'Spouse';
    String selectedGender = 'Female';
    String? selectedMarital;
    String? selectedBlood;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Add Family Member',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Relation Dropdown
                  DropdownButtonFormField<String>(
                    value: selectedRelation,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Relationship to Member *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kRelationOptions
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(
                              r,
                              style: GoogleFonts.dmSans(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          selectedRelation = val;
                          // Auto suggest standard gender based on relation
                          if ([
                            'Mother',
                            'Sister',
                            'Daughter',
                            'Grandmother',
                            'Mother-in-law',
                            'Aunt',
                            'Niece',
                          ].contains(val)) {
                            selectedGender = 'Female';
                          } else if ([
                            'Father',
                            'Brother',
                            'Son',
                            'Grandfather',
                            'Father-in-law',
                            'Uncle',
                            'Nephew',
                          ].contains(val)) {
                            selectedGender = 'Male';
                          } else if (val == 'Spouse') {
                            selectedGender = user.gender == 'Male'
                                ? 'Female'
                                : 'Male';
                          }
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),

                  _buildDateInputField(
                    ctx: ctx,
                    controller: dobCtrl,
                    label: 'Date of Birth',
                    onDatePicked: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),

                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedGender,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kGenderOptions
                          .map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(
                                g,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedGender = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedBlood,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Blood Group',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kBloodOptions
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedBlood = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  DropdownButtonFormField<String>(
                    value: selectedMarital,
                    isExpanded: true,
                    hint: Text(
                      'Select Marital Status',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Marital Status',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kMaritalOptions
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(
                              m,
                              style: GoogleFonts.dmSans(fontSize: 12.5),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      setDialogState(() => selectedMarital = val);
                    },
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: occCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Occupation',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Qualification',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maternalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Maternal Surname (Mosal)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter family member full name.',
                    isError: true,
                  );
                  return;
                }
                String normalizedDob = '';
                if (dobCtrl.text.trim().isNotEmpty) {
                  final parsed = parseFlexibleDate(dobCtrl.text.trim());
                  if (parsed == null) {
                    showGlassAlert(
                      context,
                      'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).',
                      isError: true,
                    );
                    return;
                  }
                  normalizedDob = formatIsoDate(parsed);
                }
                final newId = Repository.instance.generateNextFamilyMemberId(
                  user.id,
                );
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.addFamilyMember(
                  FamilyMember(
                    id: newId,
                    name: nameCtrl.text.trim(),
                    relation: selectedRelation,
                    dob: normalizedDob,
                    gender: selectedGender,
                    maritalStatus: selectedMarital ?? '',
                    bloodGroup: selectedBlood ?? '',
                    occupation: occCtrl.text.trim(),
                    qualification: qualCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    maternalSurname: maternalCtrl.text.trim(),
                    headMemberId: user.id,
                    headMemberName: user.fullName,
                    nativePlace: user.nativePlace,
                  ),
                );
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  '${nameCtrl.text.trim()} added to family successfully!',
                );
              },
              child: const Text('Add Member'),
            ),
          ],
        ),
      ),
    );
  }


  void _openEditFamilyMemberDialog(FamilyMember f, Member user) {
    final nameCtrl = TextEditingController(text: f.name);
    final dobCtrl = TextEditingController(text: formatDisplayDob(f.dob));
    final occCtrl = TextEditingController(text: f.occupation);
    final qualCtrl = TextEditingController(text: f.qualification);
    final phoneCtrl = TextEditingController(text: f.phone);
    final emailCtrl = TextEditingController(text: f.email);
    final maternalCtrl = TextEditingController(text: f.maternalSurname);

    List<String> relations = List.from(_kRelationOptions);
    if (!relations.contains(f.relation)) relations.add(f.relation);
    String selectedRelation = f.relation.isNotEmpty ? f.relation : 'Other';

    String selectedGender = _kGenderOptions.contains(f.gender)
        ? f.gender
        : 'Male';
    String? selectedMarital = _kMaritalOptions.contains(f.maritalStatus)
        ? f.maritalStatus
        : null;
    String? selectedBlood = _kBloodOptions.contains(f.bloodGroup)
        ? f.bloodGroup
        : null;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Edit Family Member',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),

                  DropdownButtonFormField<String>(
                    value: selectedRelation,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Relationship to Member *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: relations
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(
                              r,
                              style: GoogleFonts.dmSans(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null)
                        setDialogState(() => selectedRelation = val);
                    },
                  ),
                  const SizedBox(height: 10),

                  _buildDateInputField(
                    ctx: ctx,
                    controller: dobCtrl,
                    label: 'Date of Birth',
                    onDatePicked: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),

                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedGender,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Gender',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kGenderOptions
                          .map(
                            (g) => DropdownMenuItem(
                              value: g,
                              child: Text(
                                g,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedGender = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedBlood,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12.5,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Blood Group',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kBloodOptions
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b,
                                style: GoogleFonts.dmSans(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedBlood = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),

                  DropdownButtonFormField<String>(
                    value: selectedMarital,
                    isExpanded: true,
                    hint: Text(
                      'Select Marital Status',
                      style: GoogleFonts.dmSans(
                        fontSize: 12.5,
                        color: AppTheme.muted,
                      ),
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Marital Status',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kMaritalOptions
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(
                              m,
                              style: GoogleFonts.dmSans(fontSize: 12.5),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      setDialogState(() => selectedMarital = val);
                    },
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: occCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Occupation',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Qualification',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maternalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Maternal Surname (Mosal)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter family member full name.',
                    isError: true,
                  );
                  return;
                }
                String normalizedDob = '';
                if (dobCtrl.text.trim().isNotEmpty) {
                  final parsed = parseFlexibleDate(dobCtrl.text.trim());
                  if (parsed == null) {
                    showGlassAlert(
                      context,
                      'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).',
                      isError: true,
                    );
                    return;
                  }
                  normalizedDob = formatIsoDate(parsed);
                }
                final updated = f.copyWith(
                  name: nameCtrl.text.trim(),
                  relation: selectedRelation,
                  dob: normalizedDob,
                  gender: selectedGender,
                  maritalStatus: selectedMarital ?? '',
                  bloodGroup: selectedBlood ?? '',
                  occupation: occCtrl.text.trim(),
                  qualification: qualCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  maternalSurname: maternalCtrl.text.trim(),
                  headMemberId: f.headMemberId.isNotEmpty
                      ? f.headMemberId
                      : user.id,
                  headMemberName: f.headMemberName.isNotEmpty
                      ? f.headMemberName
                      : user.fullName,
                  nativePlace: f.nativePlace.isNotEmpty
                      ? f.nativePlace
                      : user.nativePlace,
                );
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.updateFamilyMember(updated);
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Updated details for ${nameCtrl.text.trim()}',
                );
              },
              child: const Text('Save Details'),
            ),
          ],
        ),
      ),
    );
  }


  void _confirmDeleteFamilyMember(FamilyMember f) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Remove Family Member',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: AppTheme.ink,
          ),
        ),
        content: Text(
          'Are you sure you want to remove "${f.name}" (${f.relation}) from your registered family members?',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.dmSans(color: AppTheme.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.terracotta,
            ),
            onPressed: () async {
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await Repository.instance.deleteFamilyMember(f.id);
              navigator.pop();
              if (!mounted) return;
              setState(() {});
              showGlassAlertWithMessenger(
                messenger,
                '${f.name} was removed from family records.',
              );
            },
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }


  // ==========================================================
  // TAB 4: BUSINESS DIRECTORY (WITH SECURE USER OWNERSHIP)
  // ==========================================================
  Widget _buildBusinessTab(Member user) {
    final allBiz = Repository.instance.businesses;
    final catFiltered = _businessCategoryFilter == 'All'
        ? allBiz
        : allBiz.where((b) => b.category == _businessCategoryFilter).toList();
    final q = _businessSearchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? catFiltered
        : catFiltered.where((b) {
            return b.name.toLowerCase().contains(q) ||
                b.holderName.toLowerCase().contains(q) ||
                b.category.toLowerCase().contains(q) ||
                b.city.toLowerCase().contains(q) ||
                b.address.toLowerCase().contains(q) ||
                b.phone.toLowerCase().contains(q);
          }).toList();

    final categories = [
      'All',
      'Textile',
      'IT & Software',
      'Manufacturing',
      'Food & Restaurant',
      'Real Estate',
      'Agriculture',
    ];

    return Column(
      children: [
        // Keyword Search Bar
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.pagePadding(context),
            10,
            AppResponsive.pagePadding(context),
            4,
          ),
          child: TextField(
            controller: _businessSearchCtrl,
            onChanged: (v) => setState(() => _businessSearchQuery = v),
            style: GoogleFonts.dmSans(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search business name, owner, type, or city...',
              hintStyle: GoogleFonts.dmSans(
                fontSize: 12,
                color: AppTheme.muted,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: 18,
                color: AppTheme.muted,
              ),
              suffixIcon: _businessSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 16),
                      onPressed: () {
                        _businessSearchCtrl.clear();
                        setState(() => _businessSearchQuery = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: AppTheme.surfaceWhite,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 9),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppTheme.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppTheme.line),
              ),
            ),
          ),
        ),
        // Category Pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: categories.map((cat) {
              final isSel = _businessCategoryFilter == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  showCheckmark: false,
                  label: Text(cat),
                  selected: isSel,
                  selectedColor: AppTheme.greenLight,
                  backgroundColor: AppTheme.surfaceWhite,
                  labelStyle: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                    color: isSel ? AppTheme.greenDark : AppTheme.muted,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: BorderSide(
                      color: isSel ? AppTheme.greenDark : AppTheme.line,
                    ),
                  ),
                  onSelected: (val) {
                    setState(() => _businessCategoryFilter = cat);
                  },
                ),
              );
            }).toList(),
          ),
        ),

        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.pagePadding(context),
            vertical: 6,
          ),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'Showing ${filtered.length} Listings',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openAddBusinessDialog(user),
                  icon: const Icon(Icons.add_business_outlined, size: 14),
                  label: const Text('Register Business'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyTabState(
                  icon: Icons.storefront_outlined,
                  title: 'No Business Listings Yet',
                  subtitle: 'Tap "Register Business" above to list a business.',
                )
              : LazyPaginatedListView<BusinessItem>(
                  items: filtered,
                  pageSize: 15,
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    14,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 20),
                  ),
                  itemBuilder: (context, b, index) {
                    final isOwner = _isUserOwnedBusiness(b, user);
                    final canManage =
                        isOwner || Repository.instance.isUserAdmin;

                    return GlassCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 12,
                      colorSpec: AppTheme.cardSpecAt(index + 2),
                      borderColor: isOwner
                          ? AppTheme.primaryBlue.withValues(alpha: 0.45)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.name,
                            style: GoogleFonts.dmSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.greenLight,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              b.category,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: AppTheme.greenDark,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Proprietor: ${b.holderName}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                          Text(
                            'Address: ${b.address}, ${b.city}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () => _makePhoneCall(b.phone),
                                      icon: const Icon(
                                        Icons.phone_outlined,
                                        size: 13,
                                      ),
                                      label: Text(b.phone),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                      ),
                                    ),
                                    if (isOwner)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.terracottaLight,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          'MY LISTING',
                                          style: GoogleFonts.dmSans(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.terracotta,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (canManage)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppTheme.greenDark,
                                        ),
                                        tooltip: 'Edit My Business',
                                        constraints: AppResponsive
                                            .accessibleIconConstraints,
                                        onPressed: () =>
                                            _openEditBusinessDialog(b, user),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: AppTheme.terracotta,
                                        ),
                                        tooltip: 'Delete My Business',
                                        constraints: AppResponsive
                                            .accessibleIconConstraints,
                                        onPressed: () =>
                                            _confirmDeleteBusiness(b, user),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildFamilyHeadAttachmentBanner(Member user) {
    final fam = Repository.instance.currentFamilyMember;
    if (fam == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.greenLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.green.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.family_restroom_outlined,
            size: 16,
            color: AppTheme.greenDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Family Head ID: ${user.id} (${user.fullName})\nListed by Family ID: ${fam.id} • Managed under Family Head',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTheme.greenDark,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }


  void _openAddBusinessDialog(Member user) {
    final fam = Repository.instance.currentFamilyMember;
    final nameCtrl = TextEditingController();
    final holderCtrl = TextEditingController(text: fam?.name ?? user.fullName);
    final phoneCtrl = TextEditingController(
      text: (fam != null && fam.phone.isNotEmpty) ? fam.phone : user.phone,
    );
    final emailCtrl = TextEditingController(
      text: (fam != null && fam.email.isNotEmpty) ? fam.email : user.email,
    );
    final addrCtrl = TextEditingController();
    final cityCtrl = TextEditingController(
      text: user.permanentAddress.city.isNotEmpty
          ? user.permanentAddress.city
          : 'Vapi',
    );
    final districtCtrl = TextEditingController(
      text: user.permanentAddress.district.isNotEmpty
          ? user.permanentAddress.district
          : 'Valsad',
    );
    final pinCtrl = TextEditingController(
      text: user.permanentAddress.pincode.isNotEmpty
          ? user.permanentAddress.pincode
          : '396191',
    );

    String selectedCategory = 'Textile';
    final customCategoryCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Register Community Business',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enterprise / Firm Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: holderCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Proprietor / Owner Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Business Category *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kBusinessCategories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              c,
                              style: GoogleFonts.dmSans(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null)
                        setDialogState(() => selectedCategory = val);
                    },
                  ),
                  if (selectedCategory == 'Other') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customCategoryCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Specify Business Type *',
                        hintText: 'e.g. Logistics, Diamond, Travel Agency',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Phone *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Email',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Address / Shed No. *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: cityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'City *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: districtCtrl,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pinCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pincode',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    holderCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter Business Name and Proprietor Name.',
                    isError: true,
                  );
                  return;
                }
                final resolvedCategory = selectedCategory == 'Other'
                    ? customCategoryCtrl.text.trim()
                    : selectedCategory;
                if (resolvedCategory.isEmpty) {
                  showGlassAlert(
                    context,
                    'Please specify your Business Type.',
                    isError: true,
                  );
                  return;
                }
                final newId = 'BIZ-${DateTime.now().millisecondsSinceEpoch}';
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.addBusiness(
                  BusinessItem(
                    id: newId,
                    name: nameCtrl.text.trim(),
                    holderName: holderCtrl.text.trim(),
                    category: resolvedCategory,
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    address: addrCtrl.text.trim(),
                    city: cityCtrl.text.trim(),
                    district: districtCtrl.text.trim(),
                    pincode: pinCtrl.text.trim(),
                    isOwn: true,
                    ownerMemberId: user.id,
                    listedByFamilyId: fam?.id ?? '',
                  ),
                );
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  '${nameCtrl.text.trim()} listed successfully!',
                );
              },
              child: const Text('Register Business'),
            ),
          ],
        ),
      ),
    );
  }


  void _openEditBusinessDialog(BusinessItem b, Member user) {
    // SECURITY CHECK: User can edit their own business, or Admin can manage all
    if (!_isUserOwnedBusiness(b, user) && !Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Access Denied: You cannot edit another member\'s business listing.',
        isError: true,
      );
      return;
    }

    final nameCtrl = TextEditingController(text: b.name);
    final holderCtrl = TextEditingController(text: b.holderName);
    final phoneCtrl = TextEditingController(text: b.phone);
    final emailCtrl = TextEditingController(text: b.email);
    final addrCtrl = TextEditingController(text: b.address);
    final cityCtrl = TextEditingController(text: b.city);
    final districtCtrl = TextEditingController(text: b.district);
    final pinCtrl = TextEditingController(text: b.pincode);

    final standardCategories = _kBusinessCategories
        .where((c) => c != 'Other')
        .toList();
    final isCustomCategory =
        b.category.trim().isNotEmpty &&
        !standardCategories.contains(b.category.trim());
    final customCategoryCtrl = TextEditingController(
      text: isCustomCategory ? b.category.trim() : '',
    );
    String selectedCategory = isCustomCategory
        ? 'Other'
        : (standardCategories.contains(b.category.trim())
              ? b.category.trim()
              : 'Other');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Edit My Business Listing',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enterprise / Firm Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: holderCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Proprietor / Owner Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Business Category *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: _kBusinessCategories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(
                              c,
                              style: GoogleFonts.dmSans(fontSize: 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null)
                        setDialogState(() => selectedCategory = val);
                    },
                  ),
                  if (selectedCategory == 'Other') ...[
                    const SizedBox(height: 10),
                    TextField(
                      controller: customCategoryCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Specify Business Type *',
                        hintText: 'e.g. Logistics, Diamond, Travel Agency',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Phone *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Email',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Business Address / Shed No. *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: cityCtrl,
                      decoration: const InputDecoration(
                        labelText: 'City *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: districtCtrl,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pinCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pincode',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    holderCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter Business Name and Proprietor Name.',
                    isError: true,
                  );
                  return;
                }
                final resolvedCategory = selectedCategory == 'Other'
                    ? customCategoryCtrl.text.trim()
                    : selectedCategory;
                if (resolvedCategory.isEmpty) {
                  showGlassAlert(
                    context,
                    'Please specify your Business Type.',
                    isError: true,
                  );
                  return;
                }
                final updated = b.copyWith(
                  name: nameCtrl.text.trim(),
                  holderName: holderCtrl.text.trim(),
                  category: resolvedCategory,
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  address: addrCtrl.text.trim(),
                  city: cityCtrl.text.trim(),
                  district: districtCtrl.text.trim(),
                  pincode: pinCtrl.text.trim(),
                  isOwn: true,
                  ownerMemberId: user.id,
                );
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.updateBusiness(updated);
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Business details for ${nameCtrl.text.trim()} updated successfully!',
                );
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }


  void _confirmDeleteBusiness(BusinessItem b, Member user) {
    // SECURITY CHECK: User can only delete their own business
    if (!_isUserOwnedBusiness(b, user)) {
      showGlassAlert(
        context,
        'Access Denied: You cannot delete another member\'s business listing.',
        isError: true,
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Delete Business Listing',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: AppTheme.ink,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently delete "${b.name}" from community business listings? This cannot be undone.',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.dmSans(color: AppTheme.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.terracotta,
            ),
            onPressed: () async {
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await Repository.instance.deleteBusiness(b.id);
              navigator.pop();
              if (!mounted) return;
              setState(() {});
              showGlassAlertWithMessenger(
                messenger,
                '"${b.name}" was removed from business directory.',
              );
            },
            child: const Text(
              'Delete Listing',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }


  // ==========================================================
  // TAB 5: JOB PORTAL (WITH USER OWNERSHIP & FULL CRUD)
  // ==========================================================
  static const List<String> _kJobTypes = [
    'Full Time',
    'Part Time',
    'Contract / Freelance',
    'Remote',
    'Internship',
  ];

  static const List<String> _kJobAvailability = [
    'Open to Opportunities',
    'Actively Looking',
    'Notice Period (15 Days)',
    'Notice Period (30 Days)',
    'Notice Period (60 Days)',
  ];

  Widget _buildJobTab(Member user) {
    final jobs = Repository.instance.jobs;
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppResponsive.pagePadding(context),
            12,
            AppResponsive.pagePadding(context),
            4,
          ),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'Talent & Opportunities (${jobs.length})',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppTheme.ink,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openPostJobDialog(user),
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Post Profile'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: jobs.isEmpty
              ? _buildEmptyTabState(
                  icon: Icons.work_outline,
                  title: 'No Job Profiles Posted',
                  subtitle:
                      'Tap "Post Profile" above to share your career profile.',
                )
              : LazyPaginatedListView<JobProfile>(
                  items: jobs,
                  pageSize: 15,
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    14,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 20),
                  ),
                  itemBuilder: (context, j, index) {
                    final isOwner = _isUserOwnedJob(j, user);
                    final canManage =
                        isOwner || Repository.instance.isUserAdmin;

                    return GlassCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 12,
                      colorSpec: AppTheme.cardSpecAt(index + 2),
                      borderColor: isOwner
                          ? AppTheme.primaryBlue.withValues(alpha: 0.45)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      j.name,
                                      style: GoogleFonts.dmSans(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    Text(
                                      '${j.position} • ${j.company}',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        color: AppTheme.greenDark,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                flex: 0,
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        AppResponsive.isCompactPhone(context)
                                        ? 120
                                        : 160,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.greenLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      j.availability,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9.5,
                                        color: AppTheme.greenDark,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Qualification: ${j.qualification}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                          Text(
                            'Experience: ${j.experience} • Location: ${j.location} • Type: ${j.jobType}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Skills chips
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: j.skills
                                .map(
                                  (s) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceAlt,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      s,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 10,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const Divider(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      'CTC: ₹${(j.salary / 100000).toStringAsFixed(1)} LPA',
                                      style: GoogleFonts.dmSans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => _makePhoneCall(j.phone),
                                      icon: const Icon(
                                        Icons.phone_outlined,
                                        size: 13,
                                      ),
                                      label: const Text('Contact'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                    ),
                                    if (isOwner)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.terracottaLight,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          'MY PROFILE',
                                          style: GoogleFonts.dmSans(
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.terracotta,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                if (canManage)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppTheme.greenDark,
                                        ),
                                        tooltip: 'Edit Career Profile',
                                        constraints: AppResponsive
                                            .accessibleIconConstraints,
                                        onPressed: () =>
                                            _openEditJobDialog(j, user),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: AppTheme.terracotta,
                                        ),
                                        tooltip: 'Delete Career Profile',
                                        constraints: AppResponsive
                                            .accessibleIconConstraints,
                                        onPressed: () =>
                                            _confirmDeleteJob(j, user),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _openPostJobDialog(Member user) {
    final fam = Repository.instance.currentFamilyMember;
    final nameCtrl = TextEditingController(text: fam?.name ?? user.fullName);
    final phoneCtrl = TextEditingController(
      text: (fam != null && fam.phone.isNotEmpty) ? fam.phone : user.phone,
    );
    final emailCtrl = TextEditingController(
      text: (fam != null && fam.email.isNotEmpty) ? fam.email : user.email,
    );
    final qualCtrl = TextEditingController(
      text: (fam != null && fam.qualification.isNotEmpty)
          ? fam.qualification
          : user.qualification,
    );
    final posCtrl = TextEditingController(
      text: (fam != null && fam.occupation.isNotEmpty)
          ? fam.occupation
          : user.occupation,
    );
    final compCtrl = TextEditingController();
    final expCtrl = TextEditingController(text: '1-3 Years');
    final locCtrl = TextEditingController(text: 'Vapi / Surat');
    final salaryCtrl = TextEditingController(text: '600000');
    final skillsCtrl = TextEditingController(
      text: 'Professional, Technical, Communication',
    );

    String selectedJobType = 'Full Time';
    String selectedAvail = 'Open to Opportunities';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Post Career / Talent Profile',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Candidate Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: posCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Desired Role / Position *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Highest Qualification',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: compCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Current / Previous Organization',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: expCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Experience (e.g. 2 Years)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: salaryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Expected CTC (₹ / Year)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location Preferences',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: skillsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Skills (Comma separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedJobType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Job Type',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kJobTypes
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                t,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedJobType = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedAvail,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Availability',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kJobAvailability
                          .map(
                            (a) => DropdownMenuItem(
                              value: a,
                              child: Text(
                                a,
                                style: GoogleFonts.dmSans(fontSize: 11),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedAvail = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Contact Phone *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    posCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter candidate name and role.',
                    isError: true,
                  );
                  return;
                }
                final newId = 'JOB-${DateTime.now().millisecondsSinceEpoch}';
                final skillList = skillsCtrl.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();

                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.addJobProfile(
                  JobProfile(
                    id: newId,
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    qualification: qualCtrl.text.trim(),
                    occupation: posCtrl.text.trim(),
                    skills: skillList.isNotEmpty
                        ? skillList
                        : ['Verified Member'],
                    experience: expCtrl.text.trim(),
                    company: compCtrl.text.trim().isNotEmpty
                        ? compCtrl.text.trim()
                        : 'Independent Professional',
                    position: posCtrl.text.trim(),
                    location: locCtrl.text.trim(),
                    salary: int.tryParse(salaryCtrl.text.trim()) ?? 600000,
                    jobType: selectedJobType,
                    availability: selectedAvail,
                    isOwn: true,
                    ownerMemberId: user.id,
                    listedByFamilyId: fam?.id ?? '',
                  ),
                );
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Career profile for ${nameCtrl.text.trim()} published!',
                );
              },
              child: const Text('Publish Profile'),
            ),
          ],
        ),
      ),
    );
  }


  void _openEditJobDialog(JobProfile j, Member user) {
    // SECURITY CHECK: User can edit their own career profile, or Admin can manage all
    if (!_isUserOwnedJob(j, user) && !Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Access Denied: You cannot edit another member\'s job profile.',
        isError: true,
      );
      return;
    }

    final nameCtrl = TextEditingController(text: j.name);
    final phoneCtrl = TextEditingController(text: j.phone);
    final emailCtrl = TextEditingController(text: j.email);
    final qualCtrl = TextEditingController(text: j.qualification);
    final posCtrl = TextEditingController(text: j.position);
    final compCtrl = TextEditingController(text: j.company);
    final expCtrl = TextEditingController(text: j.experience);
    final locCtrl = TextEditingController(text: j.location);
    final salaryCtrl = TextEditingController(text: j.salary.toString());
    final skillsCtrl = TextEditingController(text: j.skills.join(', '));

    List<String> jobTypes = List.from(_kJobTypes);
    if (!jobTypes.contains(j.jobType)) jobTypes.add(j.jobType);
    String selectedJobType = j.jobType;

    List<String> avails = List.from(_kJobAvailability);
    if (!avails.contains(j.availability)) avails.add(j.availability);
    String selectedAvail = j.availability;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Edit Career Profile',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 450),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Candidate Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: posCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Desired Role / Position *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Highest Qualification',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: compCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Organization / Firm',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: expCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Experience',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: salaryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'CTC (₹ / Year)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location Preferences',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: skillsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Skills (Comma separated)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedJobType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Job Type',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: jobTypes
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                t,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedJobType = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedAvail,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Availability',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: avails
                          .map(
                            (a) => DropdownMenuItem(
                              value: a,
                              child: Text(
                                a,
                                style: GoogleFonts.dmSans(fontSize: 11),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedAvail = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Contact Phone *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    posCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter candidate name and role.',
                    isError: true,
                  );
                  return;
                }
                final skillList = skillsCtrl.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();

                final updated = j.copyWith(
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  qualification: qualCtrl.text.trim(),
                  occupation: posCtrl.text.trim(),
                  position: posCtrl.text.trim(),
                  company: compCtrl.text.trim(),
                  experience: expCtrl.text.trim(),
                  location: locCtrl.text.trim(),
                  salary: int.tryParse(salaryCtrl.text.trim()) ?? j.salary,
                  skills: skillList.isNotEmpty ? skillList : j.skills,
                  jobType: selectedJobType,
                  availability: selectedAvail,
                  isOwn: true,
                  ownerMemberId: user.id,
                );

                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.updateJobProfile(updated);
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Career profile for ${nameCtrl.text.trim()} updated successfully!',
                );
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }


  void _confirmDeleteJob(JobProfile j, Member user) {
    // SECURITY CHECK: User can delete their own career profile, or Admin can manage all
    if (!_isUserOwnedJob(j, user) && !Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Access Denied: You cannot delete another member\'s job profile.',
        isError: true,
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Delete Career Profile',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: AppTheme.ink,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently delete "${j.name} - ${j.position}" from the Job Portal? This cannot be undone.',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.dmSans(color: AppTheme.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.terracotta,
            ),
            onPressed: () async {
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await Repository.instance.deleteJobProfile(j.id);
              navigator.pop();
              if (!mounted) return;
              setState(() {});
              showGlassAlertWithMessenger(
                messenger,
                'Career profile for "${j.name}" was removed.',
              );
            },
            child: const Text(
              'Delete Profile',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }


  // ==========================================================
  // TAB 6: MATRIMONIAL PORTAL (WITH USER OWNERSHIP & FULL CRUD)
  // ==========================================================
  static const List<String> _kHeights = [
    '5 ft 0 in',
    '5 ft 1 in',
    '5 ft 2 in',
    '5 ft 3 in',
    '5 ft 4 in',
    '5 ft 5 in',
    '5 ft 6 in',
    '5 ft 7 in',
    '5 ft 8 in',
    '5 ft 9 in',
    '5 ft 10 in',
    '5 ft 11 in',
    '6 ft 0 in',
    '6 ft 1 in',
    '6 ft 2 in',
  ];

  Widget _buildMatrimonialTab(Member user) {
    final allMat = Repository.instance.matrimonialProfiles;
    final filtered = _matrimonialGenderFilter == 'All'
        ? allMat
        : allMat.where((m) => m.gender == _matrimonialGenderFilter).toList();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
            AppResponsive.pagePadding(context),
            10,
            AppResponsive.pagePadding(context),
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: DropdownButtonFormField<String>(
                    initialValue: _matrimonialGenderFilter,
                    isExpanded: true,
                    dropdownColor: AppTheme.surfaceWhite,
                    iconEnabledColor: AppTheme.ink,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceWhite,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppTheme.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppTheme.line),
                      ),
                    ),
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.ink,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'All',
                        child: Text('All Profiles', overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'Male',
                        child: Text('Groom (Male)', overflow: TextOverflow.ellipsis),
                      ),
                      DropdownMenuItem(
                        value: 'Female',
                        child: Text('Bride (Female)', overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _matrimonialGenderFilter = val);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () => _openRegisterMatrimonialDialog(user),
                    icon: const Icon(Icons.favorite_border, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Register Bio Data'),
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _buildEmptyTabState(
                  icon: Icons.favorite_border,
                  title: 'No Matrimonial Profiles Yet',
                  subtitle: 'Tap "Register Biodata" above to add a matrimonial profile.',
                )
              : LazyPaginatedListView<MatrimonialProfile>(
                  items: filtered,
                  pageSize: 12,
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    14,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 20),
                  ),
                  itemBuilder: (context, m, index) {
                    final isOwner = _isUserOwnedMatrimonial(m, user);
                    final canManage =
                        isOwner || Repository.instance.isUserAdmin;

                    return GlassCard(
                      onTap: () => _showBiodataDialog(m),
                      padding: const EdgeInsets.all(14),
                      borderRadius: 12,
                      colorSpec: AppTheme.cardSpecAt(index + 2),
                      borderColor: isOwner
                          ? AppTheme.primaryBlue.withValues(alpha: 0.45)
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              ProfileAvatar(
                                photo: m.photo,
                                name: m.name,
                                radius: 24,
                                fallbackBgColor: AppTheme.terracottaLight,
                                fallbackTextColor: AppTheme.terracotta,
                                showEditBadge: canManage,
                                onTap: !canManage
                                    ? () => _showBiodataDialog(m)
                                    : () async {
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        final nextPhoto =
                                            await pickAndAdjustProfilePhoto(
                                              context,
                                              currentPhoto: m.photo,
                                              name: m.name,
                                              title: 'Update Biodata Photo',
                                              isSquare: true,
                                              highResolution: true,
                                            );
                                        if (nextPhoto == null || !mounted)
                                          return;
                                        await Repository.instance
                                            .updateMatrimonialProfile(
                                              m.copyWith(photo: nextPhoto),
                                            );
                                        if (!mounted) return;
                                        setState(() {});
                                        showGlassAlertWithMessenger(
                                          messenger,
                                          nextPhoto.isEmpty
                                              ? 'Biodata photo removed.'
                                              : 'Biodata photo updated!',
                                        );
                                      },
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      m.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.dmSans(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: AppTheme.ink,
                                      ),
                                    ),
                                    if (m.phone.trim().isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      InkWell(
                                        onTap: () => launchPhoneCall(
                                          context,
                                          m.phone.trim(),
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.phone_rounded,
                                                size: 12,
                                                color: AppTheme.primaryBlue,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  m.phone.trim(),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GoogleFonts.dmSans(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppTheme.primaryBlue,
                                                    decoration:
                                                        TextDecoration.underline,
                                                    decorationColor: AppTheme
                                                        .primaryBlue
                                                        .withValues(alpha: 0.5),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!canManage) ...[
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color: AppTheme.muted,
                                ),
                              ],
                            ],
                          ),
                          if (canManage) ...[
                            const Divider(height: 18),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    alignment: WrapAlignment.spaceBetween,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () =>
                                                _showBiodataDialog(m),
                                            icon: const Icon(
                                              Icons.visibility_outlined,
                                              size: 15,
                                            ),
                                            label: const Text('View Biodata'),
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AppTheme.greenDark,
                                              side: BorderSide(
                                                color: AppTheme.greenDark
                                                    .withValues(alpha: 0.45),
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                          ),
                                          if (isOwner)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.terracottaLight,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'MY BIODATA',
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.terracotta,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (canManage)
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _openEditMatrimonialDialog(
                                                    m,
                                                    user,
                                                  ),
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 15,
                                              ),
                                              label: const Text('Edit'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: AppTheme.blue,
                                                side: BorderSide(
                                                  color: AppTheme.blue
                                                      .withValues(alpha: 0.4),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  _confirmDeleteMatrimonial(
                                                    m,
                                                    user,
                                                  ),
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 15,
                                              ),
                                              label: const Text('Delete'),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppTheme.danger,
                                                side: BorderSide(
                                                  color: AppTheme.danger
                                                      .withValues(alpha: 0.4),
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 8,
                                                    ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showBiodataDialog(MatrimonialProfile m) {
    final photos = m.allPhotos;
    showBlurredDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.surfaceWhite,
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 480),
            maxHeight: AppResponsive.bottomSheetHeight(ctx, fraction: 0.90),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sandbox Header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                decoration: BoxDecoration(
                  gradient: AppTheme.royalBlueGradient,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(18)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.name,
                            style: GoogleFonts.dmSans(
                              fontWeight: FontWeight.w800,
                              fontSize: 16.5,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            '${m.gender} • ${formatDisplayDob(m.dob)} • ${m.height}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: const Color(0xFFDBEAFE),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (photos.isNotEmpty) ...[
                        _BiodataPhotoCarousel(photos: photos, name: m.name),
                        const SizedBox(height: 14),
                      ],
                      _buildBiodataSectionCard(
                        title: 'Personal & Physical',
                        rows: [
                          if (m.phone.trim().isNotEmpty)
                            'Phone: ${m.phone.trim()}',
                          'Gender: ${m.gender}',
                          'Birth Date: ${formatDisplayDob(m.dob)}',
                          'Height: ${m.height} • Weight: ${m.weight} kg',
                          if (m.maritalStatus.isNotEmpty)
                            'Marital Status: ${m.maritalStatus}',
                          if (m.bloodGroup.isNotEmpty)
                            'Blood Group: ${m.bloodGroup}',
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildBiodataSectionCard(
                        title: 'Education & Career',
                        rows: [
                          'Qualification: ${m.qualification}',
                          'Profession: ${m.occupation}${m.company.isNotEmpty ? " (${m.company})" : ""}',
                          'Annual Income: ₹${(m.income / 100000).toStringAsFixed(1)} Lakhs',
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildBiodataSectionCard(
                        title: 'Family Background',
                        rows: [
                          if (m.fatherDetails.isNotEmpty)
                            'Father: ${m.fatherDetails}',
                          if (m.motherDetails.isNotEmpty)
                            'Mother: ${m.motherDetails}',
                          if (m.maternalSurname.isNotEmpty)
                            'Maternal Surname (Mosal): ${m.maternalSurname}',
                          'Family Members: ${m.familyMembersCount}',
                          if (m.familyAddress.isNotEmpty)
                            'Family Address: ${m.familyAddress}',
                          if (m.nativePlace.isNotEmpty)
                            'Native Place: ${m.nativePlace}',
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildBiodataSectionCard(
                        title: 'Partner Preferences',
                        rows: [
                          'Preferred Age: ${m.prefAgeMin} - ${m.prefAgeMax} Years',
                          if (m.prefCity.isNotEmpty)
                            'Preferred Locations: ${m.prefCity}',
                          if (m.prefNotes.isNotEmpty)
                            'Expectations: ${m.prefNotes}',
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildBiodataSectionCard({
    required String title,
    required List<String> rows,
  }) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.dmSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: AppTheme.royalBlue,
            ),
          ),
          const SizedBox(height: 6),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                r,
                style: GoogleFonts.dmSans(
                  fontSize: 12.5,
                  color: AppTheme.ink,
                  height: 1.35,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }


  (String, String) _splitParentDetails(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return ('', '');
    final parenMatch = RegExp(r'^(.*?)\s*\(([^()]+)\)\s*$').firstMatch(trimmed);
    if (parenMatch != null) {
      return (
        parenMatch.group(1)?.trim() ?? '',
        parenMatch.group(2)?.trim() ?? '',
      );
    }
    for (final sep in const ['•', ' - ', ' | ', ',']) {
      final idx = trimmed.indexOf(sep);
      if (idx > 0) {
        return (
          trimmed.substring(0, idx).trim(),
          trimmed.substring(idx + sep.length).trim(),
        );
      }
    }
    return (trimmed, '');
  }

  String _joinParentDetails(String name, String occ) {
    final n = name.trim();
    final o = occ.trim();
    if (n.isNotEmpty && o.isNotEmpty) return '$n ($o)';
    return n.isNotEmpty ? n : o;
  }

  void _openRegisterMatrimonialDialog(Member user) {
    final nameCtrl = TextEditingController(text: user.fullName);
    final phoneCtrl = TextEditingController(text: user.phone);
    final dobCtrl = TextEditingController(
      text: formatDisplayDob(user.dateOfBirth),
    );
    final weightCtrl = TextEditingController(text: '60');
    final maternalCtrl = TextEditingController();
    final qualCtrl = TextEditingController(text: user.qualification);
    final occCtrl = TextEditingController(text: user.occupation);
    final compCtrl = TextEditingController();
    final incomeCtrl = TextEditingController(text: '700000');
    final fatherNameCtrl = TextEditingController();
    final fatherOccCtrl = TextEditingController();
    final motherNameCtrl = TextEditingController();
    final motherOccCtrl = TextEditingController();
    final countCtrl = TextEditingController(text: '4');
    final nativeCtrl = TextEditingController(text: user.nativePlace);
    final addrCtrl = TextEditingController(
      text: user.permanentAddress.fullAddress,
    );
    final ageMinCtrl = TextEditingController(text: '20');
    final ageMaxCtrl = TextEditingController(text: '28');
    final cityCtrl = TextEditingController(text: 'Vapi, Surat, Ahmedabad');
    final notesCtrl = TextEditingController(
      text: 'Cultured, family-oriented partner with traditional Leuva Patel values.',
    );

    String selectedGender = ['Male', 'Female'].contains(user.gender)
        ? user.gender
        : 'Male';
    String selectedHeight = '5 ft 8 in';
    String? selectedMarital = _kMaritalOptions.contains(user.maritalStatus)
        ? user.maritalStatus
        : null;
    String? selectedBlood = _kBloodOptions.contains(user.bloodGroup)
        ? user.bloodGroup
        : null;
    String selectedPhoto = '';
    final List<String> extraPhotos = <String>[];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Register Matrimonial Biodata',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 480),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  Center(
                    child: Column(
                      children: [
                        ProfileAvatar(
                          photo: selectedPhoto,
                          name: nameCtrl.text.trim().isNotEmpty
                              ? nameCtrl.text.trim()
                              : user.fullName,
                          radius: 38,
                          fallbackBgColor: AppTheme.terracottaLight,
                          fallbackTextColor: AppTheme.terracotta,
                          showEditBadge: true,
                          onTap: () async {
                            final next = await pickAndAdjustProfilePhoto(
                              ctx,
                              currentPhoto: selectedPhoto,
                              name: nameCtrl.text.trim(),
                              title: 'Upload Biodata Photo',
                              isSquare: true,
                              highResolution: true,
                            );
                            if (next != null) {
                              setDialogState(() => selectedPhoto = next);
                            }
                          },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          selectedPhoto.isEmpty
                              ? 'Tap to upload main biodata photo'
                              : 'Tap to change or adjust main photo',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildBiodataGalleryUploader(
                    ctx: ctx,
                    candidateName: nameCtrl.text.trim(),
                    extraPhotos: extraPhotos,
                    onChanged: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  _buildDialogSectionHeader('Personal Biodata'),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Candidate Full Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: 'e.g. +91 9876543210',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedGender,
                    decoration: const InputDecoration(
                      labelText: 'Gender',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Male',
                        child: Text('Male (Groom)'),
                      ),
                      DropdownMenuItem(
                        value: 'Female',
                        child: Text('Female (Bride)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null)
                        setDialogState(() => selectedGender = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildDateInputField(
                    ctx: ctx,
                    controller: dobCtrl,
                    label: 'Date of Birth',
                    onDatePicked: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedHeight,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Height',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kHeights
                          .map(
                            (h) => DropdownMenuItem(
                              value: h,
                              child: Text(
                                h,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedHeight = val);
                      },
                    ),
                    second: TextField(
                      controller: weightCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedMarital,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Marital Status',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kMaritalOptions
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                m,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedMarital = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedBlood,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Blood Group',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: _kBloodOptions
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedBlood = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maternalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Maternal Surname (Mosal)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  _buildDialogSectionHeader('Education & Career'),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Highest Qualification *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: occCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Occupation / Profession *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: compCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company / Workplace',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: incomeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Annual Income (₹ / Year)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),

                  _buildDialogSectionHeader('Family Background'),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: fatherNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Father Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: fatherOccCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Father Occupation',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: motherNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mother Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: motherOccCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mother Occupation',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: countCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Total Family Members',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: nativeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Native Place / Village',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Family Residence Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  _buildDialogSectionHeader('Partner Preferences'),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: ageMinCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Min Age',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: ageMaxCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Max Age',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Preferred Cities / Locations',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Expectations & Preferences',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    qualCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter candidate name and qualification.',
                    isError: true,
                  );
                  return;
                }
                String normalizedDob = '';
                if (dobCtrl.text.trim().isNotEmpty) {
                  final parsed = parseFlexibleDate(dobCtrl.text.trim());
                  if (parsed == null) {
                    showGlassAlert(
                      context,
                      'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).',
                      isError: true,
                    );
                    return;
                  }
                  normalizedDob = formatIsoDate(parsed);
                }
                final newId = 'MAT-${DateTime.now().millisecondsSinceEpoch}';
                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);

                await Repository.instance.addMatrimonialProfile(
                  MatrimonialProfile(
                    id: newId,
                    name: nameCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    gender: selectedGender,
                    dob: normalizedDob,
                    height: selectedHeight,
                    weight: int.tryParse(weightCtrl.text.trim()) ?? 60,
                    maritalStatus: selectedMarital ?? '',
                    bloodGroup: selectedBlood ?? '',
                    maternalSurname: maternalCtrl.text.trim(),
                    qualification: qualCtrl.text.trim(),
                    occupation: occCtrl.text.trim(),
                    company: compCtrl.text.trim(),
                    income: int.tryParse(incomeCtrl.text.trim()) ?? 600000,
                    fatherDetails: _joinParentDetails(
                      fatherNameCtrl.text,
                      fatherOccCtrl.text,
                    ),
                    motherDetails: _joinParentDetails(
                      motherNameCtrl.text,
                      motherOccCtrl.text,
                    ),
                    familyMembersCount:
                        int.tryParse(countCtrl.text.trim()) ?? 4,
                    nativePlace: nativeCtrl.text.trim(),
                    familyAddress: addrCtrl.text.trim(),
                    prefAgeMin: int.tryParse(ageMinCtrl.text.trim()) ?? 20,
                    prefAgeMax: int.tryParse(ageMaxCtrl.text.trim()) ?? 28,
                    prefCity: cityCtrl.text.trim(),
                    prefNotes: notesCtrl.text.trim(),
                    photo: selectedPhoto,
                    galleryPhotos: List<String>.from(extraPhotos),
                    isOwn: true,
                    ownerMemberId: user.id,
                    listedByFamilyId:
                        Repository.instance.currentFamilyMember?.id ?? '',
                  ),
                );
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Matrimonial profile for ${nameCtrl.text.trim()} registered!',
                );
              },
              child: const Text('Register Biodata'),
            ),
          ],
        ),
      ),
    );
  }


  void _openEditMatrimonialDialog(MatrimonialProfile m, Member user) {
    // SECURITY CHECK: User can edit their own matrimonial biodata, or Admin can manage all
    if (!_isUserOwnedMatrimonial(m, user) && !Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Access Denied: You cannot edit another member\'s matrimonial biodata.',
        isError: true,
      );
      return;
    }

    final nameCtrl = TextEditingController(text: m.name);
    final phoneCtrl = TextEditingController(text: m.phone);
    final dobCtrl = TextEditingController(text: formatDisplayDob(m.dob));
    final weightCtrl = TextEditingController(text: m.weight.toString());
    final maternalCtrl = TextEditingController(text: m.maternalSurname);
    final qualCtrl = TextEditingController(text: m.qualification);
    final occCtrl = TextEditingController(text: m.occupation);
    final compCtrl = TextEditingController(text: m.company);
    final incomeCtrl = TextEditingController(text: m.income.toString());
    final (initFatherName, initFatherOcc) =
        _splitParentDetails(m.fatherDetails);
    final (initMotherName, initMotherOcc) =
        _splitParentDetails(m.motherDetails);
    final fatherNameCtrl = TextEditingController(text: initFatherName);
    final fatherOccCtrl = TextEditingController(text: initFatherOcc);
    final motherNameCtrl = TextEditingController(text: initMotherName);
    final motherOccCtrl = TextEditingController(text: initMotherOcc);
    final countCtrl = TextEditingController(
      text: m.familyMembersCount.toString(),
    );
    final nativeCtrl = TextEditingController(text: m.nativePlace);
    final addrCtrl = TextEditingController(text: m.familyAddress);
    final ageMinCtrl = TextEditingController(text: m.prefAgeMin.toString());
    final ageMaxCtrl = TextEditingController(text: m.prefAgeMax.toString());
    final cityCtrl = TextEditingController(text: m.prefCity);
    final notesCtrl = TextEditingController(text: m.prefNotes);

    String selectedGender = ['Male', 'Female'].contains(m.gender)
        ? m.gender
        : 'Male';

    List<String> heights = List.from(_kHeights);
    if (!heights.contains(m.height)) heights.add(m.height);
    String selectedHeight = m.height.isNotEmpty ? m.height : '5 ft 8 in';

    List<String> maritals = List.from(_kMaritalOptions);
    if (m.maritalStatus.isNotEmpty && !maritals.contains(m.maritalStatus)) {
      maritals.add(m.maritalStatus);
    }
    String? selectedMarital = m.maritalStatus.isNotEmpty
        ? m.maritalStatus
        : null;

    List<String> bloods = List.from(_kBloodOptions);
    if (m.bloodGroup.isNotEmpty && !bloods.contains(m.bloodGroup)) {
      bloods.add(m.bloodGroup);
    }
    String? selectedBlood = m.bloodGroup.isNotEmpty ? m.bloodGroup : null;
    String selectedPhoto = m.photo;
    final List<String> extraPhotos = List<String>.from(m.galleryPhotos);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.paper,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: Text(
            'Edit Matrimonial Biodata',
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppTheme.ink,
            ),
          ),
          content: SizedBox(
            width: AppResponsive.dialogContentWidth(ctx, maxWidth: 480),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildFamilyHeadAttachmentBanner(user),
                  Center(
                    child: Column(
                      children: [
                        ProfileAvatar(
                          photo: selectedPhoto,
                          name: nameCtrl.text.trim().isNotEmpty
                              ? nameCtrl.text.trim()
                              : user.fullName,
                          radius: 38,
                          fallbackBgColor: AppTheme.terracottaLight,
                          fallbackTextColor: AppTheme.terracotta,
                          showEditBadge: true,
                          onTap: () async {
                            final next = await pickAndAdjustProfilePhoto(
                              ctx,
                              currentPhoto: selectedPhoto,
                              name: nameCtrl.text.trim(),
                              title: 'Upload Biodata Photo',
                              isSquare: true,
                              highResolution: true,
                            );
                            if (next != null) {
                              setDialogState(() => selectedPhoto = next);
                            }
                          },
                        ),
                        const SizedBox(height: 6),
                        Text(
                          selectedPhoto.isEmpty
                              ? 'Tap to upload main biodata photo'
                              : 'Tap to change or adjust main photo',
                          style: GoogleFonts.dmSans(
                            fontSize: 11,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildBiodataGalleryUploader(
                    ctx: ctx,
                    candidateName: nameCtrl.text.trim(),
                    extraPhotos: extraPhotos,
                    onChanged: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  _buildDialogSectionHeader('Personal Biodata'),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Candidate Full Name *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: 'e.g. +91 9876543210',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: selectedGender,
                    decoration: const InputDecoration(
                      labelText: 'Gender',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Male',
                        child: Text('Male (Groom)'),
                      ),
                      DropdownMenuItem(
                        value: 'Female',
                        child: Text('Female (Bride)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null)
                        setDialogState(() => selectedGender = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  _buildDateInputField(
                    ctx: ctx,
                    controller: dobCtrl,
                    label: 'Date of Birth',
                    onDatePicked: () => setDialogState(() {}),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedHeight,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Height',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: heights
                          .map(
                            (h) => DropdownMenuItem(
                              value: h,
                              child: Text(
                                h,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null)
                          setDialogState(() => selectedHeight = val);
                      },
                    ),
                    second: TextField(
                      controller: weightCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: DropdownButtonFormField<String>(
                      value: selectedMarital,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Marital Status',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: maritals
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                m,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedMarital = val);
                      },
                    ),
                    second: DropdownButtonFormField<String>(
                      value: selectedBlood,
                      isExpanded: true,
                      hint: Text(
                        'Select',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppTheme.muted,
                        ),
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Blood Group',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: bloods
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b,
                                style: GoogleFonts.dmSans(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        setDialogState(() => selectedBlood = val);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: maternalCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Maternal Surname (Mosal)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  _buildDialogSectionHeader('Education & Career'),
                  TextField(
                    controller: qualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Highest Qualification *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: occCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Occupation / Profession *',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: compCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Company / Workplace',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: incomeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Annual Income (₹ / Year)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),

                  _buildDialogSectionHeader('Family Background'),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: fatherNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Father Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: fatherOccCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Father Occupation',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: motherNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mother Name',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: motherOccCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mother Occupation',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: countCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Total Family Members',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: nativeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Native Place / Village',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Family Residence Address',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),

                  _buildDialogSectionHeader('Partner Preferences'),
                  ResponsiveFormPair(
                    spacing: 8,
                    first: TextField(
                      controller: ageMinCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Min Age',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                    second: TextField(
                      controller: ageMaxCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Max Age',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Preferred Cities / Locations',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Expectations & Preferences',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.dmSans(color: AppTheme.muted),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty ||
                    qualCtrl.text.trim().isEmpty) {
                  showGlassAlert(
                    context,
                    'Please enter candidate name and qualification.',
                    isError: true,
                  );
                  return;
                }
                String normalizedDob = '';
                if (dobCtrl.text.trim().isNotEmpty) {
                  final parsed = parseFlexibleDate(dobCtrl.text.trim());
                  if (parsed == null) {
                    showGlassAlert(
                      context,
                      'Please enter a valid Date of Birth (YYYY-MM-DD or DD-MM-YYYY).',
                      isError: true,
                    );
                    return;
                  }
                  normalizedDob = formatIsoDate(parsed);
                }
                final updated = m.copyWith(
                  name: nameCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  gender: selectedGender,
                  dob: normalizedDob,
                  height: selectedHeight,
                  weight: int.tryParse(weightCtrl.text.trim()) ?? m.weight,
                  maritalStatus: selectedMarital ?? '',
                  bloodGroup: selectedBlood ?? '',
                  maternalSurname: maternalCtrl.text.trim(),
                  qualification: qualCtrl.text.trim(),
                  occupation: occCtrl.text.trim(),
                  company: compCtrl.text.trim(),
                  income: int.tryParse(incomeCtrl.text.trim()) ?? m.income,
                  fatherDetails: _joinParentDetails(
                    fatherNameCtrl.text,
                    fatherOccCtrl.text,
                  ),
                  motherDetails: _joinParentDetails(
                    motherNameCtrl.text,
                    motherOccCtrl.text,
                  ),
                  familyMembersCount:
                      int.tryParse(countCtrl.text.trim()) ??
                      m.familyMembersCount,
                  nativePlace: nativeCtrl.text.trim(),
                  familyAddress: addrCtrl.text.trim(),
                  prefAgeMin:
                      int.tryParse(ageMinCtrl.text.trim()) ?? m.prefAgeMin,
                  prefAgeMax:
                      int.tryParse(ageMaxCtrl.text.trim()) ?? m.prefAgeMax,
                  prefCity: cityCtrl.text.trim(),
                  prefNotes: notesCtrl.text.trim(),
                  photo: selectedPhoto,
                  galleryPhotos: List<String>.from(extraPhotos),
                  isOwn: true,
                  ownerMemberId: user.id,
                );

                final navigator = Navigator.of(ctx);
                final messenger = ScaffoldMessenger.of(context);
                await Repository.instance.updateMatrimonialProfile(updated);
                navigator.pop();
                if (!mounted) return;
                setState(() {});
                showGlassAlertWithMessenger(
                  messenger,
                  'Matrimonial profile for ${nameCtrl.text.trim()} updated successfully!',
                );
              },
              child: const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }


  void _confirmDeleteMatrimonial(MatrimonialProfile m, Member user) {
    // SECURITY CHECK: User can delete their own matrimonial biodata, or Admin can manage all
    if (!_isUserOwnedMatrimonial(m, user) && !Repository.instance.isUserAdmin) {
      showGlassAlert(
        context,
        'Access Denied: You cannot delete another member\'s matrimonial biodata.',
        isError: true,
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Delete Matrimonial Biodata',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: AppTheme.ink,
          ),
        ),
        content: Text(
          'Are you sure you want to permanently remove "${m.name}"\'s matrimonial biodata from the community register? This cannot be undone.',
          style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.dmSans(color: AppTheme.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.terracotta,
            ),
            onPressed: () async {
              final navigator = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              await Repository.instance.deleteMatrimonialProfile(m.id);
              navigator.pop();
              if (!mounted) return;
              setState(() {});
              showGlassAlertWithMessenger(
                messenger,
                'Matrimonial profile for "${m.name}" was removed.',
              );
            },
            child: const Text(
              'Delete Biodata',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }


  void _showMemberPhotoPreview(Member m) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTheme.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: AppResponsive.dialogInsetPadding(ctx),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.fullName,
                          style: GoogleFonts.dmSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        Text(
                          m.id,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.royalBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: AppTheme.muted),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: TrusteePhotoAvatar(
                  photo: m.avatar,
                  name: m.fullName,
                  width: 240,
                  height: 240,
                  borderRadius: 14,
                  fallbackBgColor: AppTheme.blueTint,
                  fallbackTextColor: AppTheme.royalBlue,
                  circleFallback: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  // ==========================================================
  // TAB 7: MEMBERS
  // ==========================================================
  Widget _buildDirectoryTab() {
    final all = Repository.instance.allMembers;
    final filtered = all.where((m) {
      final matchSearch = m.matchesSearch(_directorySearch);
      final matchBlood =
          _selectedBloodFilter == 'All' || m.bloodGroup == _selectedBloodFilter;
      return matchSearch && matchBlood;
    }).toList();

    if (_directorySortBy == 'Name') {
      filtered.sort(
        (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      );
    } else {
      filtered.sort((a, b) => a.id.compareTo(b.id));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.royalNavy.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: TextField(
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      color: AppTheme.ink,
                    ),
                    decoration: InputDecoration(
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppTheme.royalBlue,
                      ),
                      hintText: 'Search members by name, ID, city, native place...',
                      hintStyle: GoogleFonts.dmSans(
                        fontSize: 13,
                        color: AppTheme.muted,
                      ),
                      filled: true,
                      fillColor: AppTheme.surfaceWhite,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppTheme.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: AppTheme.vibrantBlue,
                          width: 1.6,
                        ),
                      ),
                    ),
                    onChanged: (val) => setState(() => _directorySearch = val),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.line),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.royalNavy.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _directorySortBy,
                    dropdownColor: AppTheme.surfaceWhite,
                    iconEnabledColor: AppTheme.ink,
                    items: ['ID', 'Name']
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              'Sort: $s',
                              style: GoogleFonts.dmSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _directorySortBy = val);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppResponsive.pagePadding(context),
            vertical: 4,
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'B+', 'O+', 'A+', 'AB+'].map((bg) {
                final isSel = _selectedBloodFilter == bg;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    showCheckmark: false,
                    label: Text(bg),
                    labelStyle: GoogleFonts.dmSans(
                      fontSize: 12.5,
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                      color: isSel ? AppTheme.textWhite : AppTheme.ink,
                    ),
                    selected: isSel,
                    selectedColor: AppTheme.royalBlue,
                    backgroundColor: AppTheme.surfaceWhite,
                    side: BorderSide(
                      color: isSel ? AppTheme.royalBlue : AppTheme.line,
                      width: 1.1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedBloodFilter = bg),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        Expanded(
          child: LazyPaginatedListView<Member>(
            items: filtered,
            pageSize: 20,
            onRefresh: _refreshDirectoryFromSheets,
            refreshColor: AppTheme.royalBlue,
            padding: EdgeInsets.fromLTRB(
              AppResponsive.pagePadding(context),
              12,
              AppResponsive.pagePadding(context),
              AppResponsive.scrollBottomPadding(context, extra: 20),
            ),
            itemBuilder: (context, m, index) {
              return GlassCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 14,
                enableBlur: false,
                tintColor: AppTheme.surfaceWhite,
                opacity: 0.96,
                borderColor: AppTheme.line,
                cornerWaveColor: AppTheme.royalBlue,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.royalBlue.withValues(alpha: 0.30),
                          width: 1.5,
                        ),
                      ),
                      child: ProfileAvatar(
                        photo: m.avatar,
                        name: m.fullName,
                        radius: 23,
                        fallbackBgColor: AppTheme.blueTint,
                        fallbackTextColor: AppTheme.royalBlue,
                        onTap: () => _showMemberPhotoPreview(m),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m.fullName,
                            style: GoogleFonts.dmSans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${m.id} • Blood: ${m.bloodGroup}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.royalBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${m.occupation} • ${m.permanentAddress.city}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.blueTint,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.line, width: 1),
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.phone_outlined,
                          size: 18,
                          color: AppTheme.royalBlue,
                        ),
                        onPressed: () => _makePhoneCall(m.phone),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyTabState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: AppTheme.muted.withOpacity(0.5)),
            const SizedBox(height: 12),
            Text(
              title,
              style: GoogleFonts.dmSans(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: GoogleFonts.dmSans(fontSize: 12.5, color: AppTheme.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildRoleBadgePill(MemberRoleStyle style) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: style.accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: style.accentColor.withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Text(
        style.badgeText,
        style: GoogleFonts.dmSans(
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: style.accentColor,
          letterSpacing: 0.4,
        ),
      ),
    );
  }


  Future<void> _refreshDirectoryFromSheets() async {
    HapticFeedback.lightImpact();
    var failed = false;
    try {
      await Future.wait([
        Repository.instance.syncWithGoogleSheets(),
        Repository.instance.syncMyAttendedEvents(),
      ]);
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() => _lastRefreshFailed = failed);
    }
  }

  Widget _buildUpcomingEventsOverviewCard(
    List<EventItem> upcomingEvents,
    List<AttendedEventItem> attended,
  ) {
    final evt = upcomingEvents.first;
    final details = [
      if (evt.date.isNotEmpty) evt.date,
      if (evt.startTime.isNotEmpty) evt.startTime,
      if (evt.venue.isNotEmpty) evt.venue,
    ].join(' • ');
    final isCheckedIn = attended.any((a) => a.eventId.trim() == evt.id.trim());
    final stLower = evt.status.trim().toLowerCase();
    final isOngoing =
        stLower.contains('active') ||
        stLower.contains('ongoing') ||
        stLower.contains('live');
    final isPendingOngoing = isOngoing && !isCheckedIn;
    final isDark = AppTheme.isDark;
    final greenBg = isDark ? const Color(0xFF142E1E) : const Color(0xFFDCFCE7);
    final greenFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final redBg = isDark ? const Color(0xFF2E1416) : const Color(0xFFFEE2E2);
    final redFg = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

    return GlassCard(
      padding: EdgeInsets.all(AppResponsive.cardPadding(context)),
      borderRadius: 14,
      colorSpec: AppTheme.cardSpecAt(2),
      onTap: () => showMemberEventDetailsDialog(
        context,
        title: evt.title,
        statusLabel: isCheckedIn
            ? 'CHECKED IN'
            : isPendingOngoing
            ? 'PENDING'
            : evt.status.toUpperCase(),
        isCheckedIn: isCheckedIn,
        isPendingOngoing: isPendingOngoing,
        date: evt.date,
        time: evt.startTime,
        location: evt.venue,
        description: evt.description,
        onShare: () => showBrandedShareCardDialog(
          context,
          type: BrandedCardType.eventInvite,
          title: evt.title,
          subtitle: evt.description.isNotEmpty ? evt.description : details,
          badge: 'SAMAJ EVENT',
          footerNote: details.isNotEmpty ? details : 'SLPS Vapi Event',
          deepLinkUrl: buildSlpsDeepLink(type: 'event', id: evt.id),
          eventDate: evt.date,
          eventTime: evt.startTime,
          eventLocation: evt.venue,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isCheckedIn
                        ? greenBg
                        : isPendingOngoing
                        ? redBg
                        : AppTheme.blueTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCheckedIn
                            ? Icons.verified_rounded
                            : isPendingOngoing
                            ? Icons.pending_actions_rounded
                            : Icons.event_rounded,
                        size: 13,
                        color: isCheckedIn
                            ? greenFg
                            : isPendingOngoing
                            ? redFg
                            : AppTheme.primaryBlue,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isCheckedIn
                            ? 'CHECKED IN'
                            : isPendingOngoing
                            ? 'ONGOING • PENDING'
                            : 'UPCOMING EVENT',
                        style: GoogleFonts.dmSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isCheckedIn
                              ? greenFg
                              : isPendingOngoing
                              ? redFg
                              : AppTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedTab = 24),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    upcomingEvents.length > 1
                        ? 'All Events (${upcomingEvents.length})'
                        : 'View Events',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            evt.title,
            style: GoogleFonts.dmSans(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              details,
              style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
            ),
          ],
          if (evt.description.trim().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              evt.description.trim(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                color: AppTheme.ink.withValues(alpha: 0.85),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Flexible(
                child: Text(
                  'Tap to view full event details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 11,
                color: AppTheme.primaryBlue,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMyAttendedEventsCard(
    List<AttendedEventItem> attended, {
    List<EventItem> ongoingEvents = const [],
  }) {
    final totalCount = attended.length + ongoingEvents.length;
    if (totalCount == 0) return const SizedBox.shrink();

    final safeIdx = _selectedCheckInCardIdx.clamp(0, totalCount - 1);
    final isAttendedItem = safeIdx < attended.length;
    final AttendedEventItem? attendedItem =
        isAttendedItem ? attended[safeIdx] : null;
    final EventItem? pendingEvent =
        !isAttendedItem ? ongoingEvents[safeIdx - attended.length] : null;

    final title = attendedItem?.title ?? pendingEvent?.title ?? '';
    final eventId = attendedItem?.eventId ?? pendingEvent?.id ?? '';
    final matchedEvent = Repository.instance.events
        .where((e) => e.id.trim() == eventId.trim())
        .firstOrNull;
    final rawDescription =
        attendedItem?.description ?? pendingEvent?.description ?? '';
    final description = rawDescription.trim().isNotEmpty
        ? rawDescription
        : (matchedEvent?.description ?? '');
    final rawDate = attendedItem?.date ?? pendingEvent?.date ?? '';
    final date = rawDate.trim().isNotEmpty
        ? rawDate
        : (matchedEvent?.date ?? '');
    final rawTime = attendedItem?.time ?? pendingEvent?.startTime ?? '';
    final time = rawTime.trim().isNotEmpty
        ? rawTime
        : (matchedEvent?.startTime ?? '');
    final rawLocation = attendedItem?.location ?? pendingEvent?.venue ?? '';
    final location = rawLocation.trim().isNotEmpty
        ? rawLocation
        : (matchedEvent?.venue ?? '');
    final scannedAt = attendedItem?.scannedAt ?? '';

    final details = [
      if (date.isNotEmpty) date,
      if (time.isNotEmpty) time,
      if (location.isNotEmpty) location,
    ].join(' • ');

    final isDark = AppTheme.isDark;
    final greenBg = isDark ? const Color(0xFF142E1E) : const Color(0xFFDCFCE7);
    final greenFg = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    final redBg = isDark ? const Color(0xFF2E1416) : const Color(0xFFFEE2E2);
    final redFg = isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

    final repo = Repository.instance;
    final activeUserName =
        repo.currentFamilyMember?.name ?? repo.currentUser?.fullName ?? '';
    final activeUserId =
        repo.currentFamilyMember?.id ?? repo.currentUser?.id ?? '';

    return GlassCard(
      padding: EdgeInsets.all(AppResponsive.cardPadding(context)),
      borderRadius: 14,
      colorSpec: AppTheme.cardSpecAt(1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: isAttendedItem ? greenBg : redBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAttendedItem
                            ? Icons.verified_rounded
                            : Icons.pending_actions_rounded,
                        size: 13,
                        color: isAttendedItem ? greenFg : redFg,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAttendedItem ? 'CHECKED IN' : 'PENDING CHECK-IN',
                        style: GoogleFonts.dmSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: isAttendedItem ? greenFg : redFg,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedTab = 24),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    totalCount > 1 ? 'View All ($totalCount)' : 'View',
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (totalCount > 1) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: totalCount,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final selected = idx == safeIdx;
                  final itemIsChecked = idx < attended.length;
                  final label = itemIsChecked
                      ? attended[idx].title
                      : ongoingEvents[idx - attended.length].title;
                  final dotColor = itemIsChecked ? greenFg : redFg;
                  return InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _selectedCheckInCardIdx = idx),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? (itemIsChecked ? greenBg : redBg)
                            : AppTheme.surfaceAlt,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? dotColor : AppTheme.line,
                          width: selected ? 1.2 : 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 140),
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? dotColor : AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.dmSans(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              details,
              style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
            ),
          ],
          if (scannedAt.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              'Checked in at $scannedAt',
              style: GoogleFonts.dmSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: greenFg,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: isAttendedItem
                ? ElevatedButton.icon(
                    onPressed: () => showBrandedShareCardDialog(
                      context,
                      type: BrandedCardType.eventCheckIn,
                      title: "I'm at $title!",
                      subtitle: description.isNotEmpty ? description : details,
                      badge: "I'M ATTENDING",
                      footerNote: details.isNotEmpty
                          ? details
                          : 'Checked in at SLPS Vapi',
                      deepLinkUrl: buildSlpsDeepLink(
                        type: 'event',
                        id: eventId,
                      ),
                      memberName: activeUserName,
                      memberId: activeUserId,
                      eventDate: date,
                      eventTime: time,
                      eventLocation: location,
                      checkedInAt: scannedAt,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: greenFg,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text('Share Check-in (9:16)'),
                  )
                : OutlinedButton.icon(
                    onPressed: () => setState(() => _selectedTab = 10),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: redFg,
                      side: BorderSide(color: redFg, width: 1.2),
                    ),
                    icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                    label: const Text('Pending • Show Digital ID at Venue'),
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // TAB 8: MANAGING COMMITTEE
  // ==========================================================
  String _resolveCommitteeAvatar(CommitteeMember c) {
    final all = Repository.instance.allMembers;
    if (c.memberId.isNotEmpty) {
      final byId = all.where((m) => m.id == c.memberId);
      if (byId.isNotEmpty && byId.first.avatar.trim().isNotEmpty) {
        return byId.first.avatar;
      }
    }
    final cleanPhone = c.phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length >= 10) {
      final tail = cleanPhone.substring(cleanPhone.length - 10);
      for (final m in all) {
        final mDigits = m.phone.replaceAll(RegExp(r'\D'), '');
        if (mDigits.endsWith(tail) && m.avatar.trim().isNotEmpty) {
          return m.avatar;
        }
      }
    }
    return '';
  }

  String _resolveCommitteeOccupation(CommitteeMember c) {
    if (c.occupation.trim().isNotEmpty) return c.occupation.trim();
    final all = Repository.instance.allMembers;
    if (c.memberId.isNotEmpty) {
      final byId = all.where((m) => m.id == c.memberId);
      if (byId.isNotEmpty && byId.first.occupation.trim().isNotEmpty) {
        return byId.first.occupation.trim();
      }
    }
    final cleanPhone = c.phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.length >= 10) {
      final tail = cleanPhone.substring(cleanPhone.length - 10);
      for (final m in all) {
        final mDigits = m.phone.replaceAll(RegExp(r'\D'), '');
        if (mDigits.endsWith(tail) && m.occupation.trim().isNotEmpty) {
          return m.occupation.trim();
        }
      }
    }
    return '';
  }

  void _showEditCommitteeDesignationDialog(CommitteeMember c) {
    final ctrl = TextEditingController(
      text: c.designation.trim().isNotEmpty
          ? c.designation.trim()
          : 'Committee Member',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Edit Designation',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.name,
              style: GoogleFonts.dmSans(
                fontWeight: FontWeight.w600,
                color: AppTheme.muted,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'Designation',
                hintText:
                    'e.g. President, Vice President, Secretary, Treasurer',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final nextDesig = ctrl.text.trim().isNotEmpty
                  ? ctrl.text.trim()
                  : 'Committee Member';
              Navigator.of(ctx).pop();
              await Repository.instance.adminUpdateCommitteeDesignation(
                c,
                nextDesig,
              );
              if (mounted) {
                setState(() {});
                showGlassAlert(context, 'Updated designation to "$nextDesig".');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _buildCommitteeTab() {
    final committee = Repository.instance.committee;
    final isStaffAdmin = Repository.instance.isUserAdmin;
    if (committee.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshDirectoryFromSheets,
        color: AppTheme.greenDark,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: _buildEmptyTabState(
                icon: Icons.account_balance_outlined,
                title: 'No Committee Listings Yet',
                subtitle: 'Managing committee details will appear here once published.',
              ),
            ),
          ),
        ),
      );
    }
    return LazyPaginatedListView<CommitteeMember>(
      items: committee,
      pageSize: 15,
      onRefresh: _refreshDirectoryFromSheets,
      refreshColor: AppTheme.greenDark,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        16,
        AppResponsive.pagePadding(context),
        AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      itemBuilder: (context, c, index) {
        final roleStyle = MemberRoleStyle.fromRole(
          c.isTrustee ? 'Trustee' : c.role,
        );
        final matchedAvatar = _resolveCommitteeAvatar(c);
        final matchedOccupation = _resolveCommitteeOccupation(c);
        return GlassCard(
          padding: const EdgeInsets.all(14),
          borderRadius: 12,
          colorSpec: AppTheme.cardSpecAt(index + 1),
          borderColor: c.isTrustee
              ? roleStyle.accentColor.withValues(alpha: 0.45)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileAvatar(
                    photo: matchedAvatar,
                    name: c.name,
                    radius: 22,
                    fallbackBgColor: roleStyle.accentColor.withValues(
                      alpha: 0.14,
                    ),
                    fallbackTextColor: roleStyle.accentColor,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                c.name,
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            if (isStaffAdmin)
                              IconButton(
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.muted,
                                ),
                                tooltip: 'Edit Designation',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () =>
                                    _showEditCommitteeDesignationDialog(c),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              c.designation,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: roleStyle.accentColor,
                              ),
                            ),
                            _buildRoleBadgePill(roleStyle),
                          ],
                        ),
                        if (c.memberId.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            'ID: ${c.memberId.trim()}',
                            style: GoogleFonts.dmSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                        if (matchedOccupation.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Occupation: $matchedOccupation',
                            style: GoogleFonts.dmSans(
                              fontSize: 11.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (c.phone.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _makePhoneCall(c.phone),
                      icon: const Icon(Icons.phone_outlined, size: 13),
                      label: Text(c.phone),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }


  String _resolveTrusteeAvatar(TrusteeMember t) {
    final direct = t.photo.trim();
    final tId = t.memberId.trim().toLowerCase();
    final tPhone = t.phone.replaceAll(RegExp(r'\D+'), '');
    final tName = t.name.trim().toLowerCase();
    for (final m in Repository.instance.allMembers) {
      final mAvatar = m.avatar.trim();
      if (mAvatar.isEmpty) continue;
      final mId = m.id.trim().toLowerCase();
      final mPhone = m.phone.replaceAll(RegExp(r'\D+'), '');
      final mName = m.fullName.trim().toLowerCase();
      final matches = (tId.isNotEmpty && mId == tId) ||
          (tPhone.length >= 10 &&
              mPhone.length >= 10 &&
              mPhone.endsWith(tPhone.substring(tPhone.length - 10))) ||
          (tName.isNotEmpty && mName == tName);
      if (matches) {
        if (direct.isEmpty || mAvatar.length > direct.length) {
          return mAvatar;
        }
        return direct;
      }
    }
    return direct;
  }

  // ==========================================================
  // TAB 9: BOARD OF TRUSTEES
  // ==========================================================
  Widget _buildTrusteesTab() {
    final trustees = Repository.instance.trustees;
    final isStaffAdmin = Repository.instance.isUserAdmin;
    if (trustees.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshDirectoryFromSheets,
        color: AppTheme.greenDark,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: _buildEmptyTabState(
                icon: Icons.stars_outlined,
                title: 'No Trustees Listed Yet',
                subtitle: 'Members holding the Trustee tag will appear here.',
              ),
            ),
          ),
        ),
      );
    }
    return LazyPaginatedListView<TrusteeMember>(
      items: trustees,
      pageSize: 15,
      onRefresh: _refreshDirectoryFromSheets,
      refreshColor: AppTheme.greenDark,
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        16,
        AppResponsive.pagePadding(context),
        AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      itemBuilder: (context, t, index) {
        final designation = t.designation.trim().isNotEmpty
            ? t.designation.trim()
            : 'Trustee';
        final roleStyle = MemberRoleStyle.fromRole('Trustee');
        final isHighlighted =
            designation == 'President' || designation == 'Vice President';
        final matchedPhoto = _resolveTrusteeAvatar(t);

        return GlassCard(
          onTap: () => _showTrusteePhotoDialog(t, designation, matchedPhoto),
          padding: const EdgeInsets.all(14),
          borderRadius: 12,
          colorSpec: AppTheme.cardSpecAt(index + 1),
          borderColor: isHighlighted
              ? AppTheme.terracotta.withValues(alpha: 0.65)
              : roleStyle.accentColor.withValues(alpha: 0.45),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: () =>
                        _showTrusteePhotoDialog(t, designation, matchedPhoto),
                    child: ProfileAvatar(
                      photo: matchedPhoto,
                      name: t.name,
                      radius: 26,
                      fallbackBgColor: roleStyle.accentColor.withValues(
                        alpha: 0.14,
                      ),
                      fallbackTextColor: roleStyle.accentColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                t.name,
                                style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ),
                            if (isStaffAdmin)
                              IconButton(
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.muted,
                                ),
                                tooltip: 'Edit Designation',
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                padding: EdgeInsets.zero,
                                onPressed: () =>
                                    _showEditTrusteeDesignationDialog(t),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (designation.toLowerCase() != 'trustee')
                              Text(
                                designation,
                                style: GoogleFonts.dmSans(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: isHighlighted
                                      ? AppTheme.terracotta
                                      : roleStyle.accentColor,
                                ),
                              ),
                            _buildRoleBadgePill(roleStyle),
                          ],
                        ),
                        if (t.address.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            t.address.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (t.bio.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  t.bio.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 12.5,
                    color: AppTheme.muted,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showTrusteePhotoDialog(
    TrusteeMember t,
    String designation,
    String photo,
  ) {
    final roleStyle = MemberRoleStyle.fromRole('Trustee');
    showBlurredDialog(
      context: context,
      barrierDismissible: true,
      blurSigma: 8.0,
      builder: (ctx) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Material(
            color: Colors.transparent,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Circular full-resolution image with no square background
                Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.38),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: TrusteePhotoAvatar(
                      photo: photo,
                      name: t.name,
                      width: 240,
                      height: 240,
                      borderRadius: 120,
                      fallbackBgColor: roleStyle.accentColor.withValues(
                        alpha: 0.22,
                      ),
                      fallbackTextColor: Colors.white,
                      circleFallback: true,
                      fullResolution: true,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  t.name,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    designation,
                    style: GoogleFonts.dmSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                TextButton.icon(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: Text(
                    'Close',
                    style: GoogleFonts.dmSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditTrusteeDesignationDialog(TrusteeMember t) {
    const options = ['Trustee', 'President', 'Vice President'];
    final current = t.designation.trim();
    String selected = options.contains(current) ? current : 'Trustee';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            'Edit Designation',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.name,
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w600,
                  color: AppTheme.muted,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selected,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Designation',
                ),
                items: options
                    .map(
                      (opt) => DropdownMenuItem(
                        value: opt,
                        child: Text(opt),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selected = val);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await Repository.instance.adminAddOrUpdateTrustee(
                  t.copyWith(designation: selected),
                );
                if (mounted) {
                  showGlassAlert(context, 'Updated designation to "$selected".');
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }


  // ==========================================================
  // TAB 10: ANNOUNCEMENTS & CIRCULARS
  // ==========================================================
  Widget _buildAnnouncementsTab() {
    final list = List<AnnouncementItem>.from(Repository.instance.announcements)
      ..sort((a, b) {
        if (a.pinned == b.pinned) return 0;
        return a.pinned ? -1 : 1;
      });
    return RefreshIndicator(
      onRefresh: _refreshDirectoryFromSheets,
      color: AppTheme.royalBlue,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: EdgeInsets.all(AppResponsive.pagePadding(context)),
              children: [
                const SizedBox(height: 36),
                EmptyStateView(
                  icon: Icons.campaign_outlined,
                  title: 'No Notices Available',
                  message:
                      'Community circulars, announcements, and pinned updates will appear here.',
                  actionLabel: 'Refresh Notices',
                  onAction: _refreshDirectoryFromSheets,
                ),
              ],
            )
          : LazyPaginatedListView<AnnouncementItem>(
              items: list,
              pageSize: 12,
              separatorHeight: 12,
              padding: EdgeInsets.fromLTRB(
                AppResponsive.pagePadding(context),
                16,
                AppResponsive.pagePadding(context),
                AppResponsive.scrollBottomPadding(context, extra: 20),
              ),
              itemBuilder: (context, a, index) {
                final isUrgent = a.priority.toLowerCase() == 'urgent';
                final isImportant = a.priority.toLowerCase() == 'important';
                final isHighlighted =
                    widget.highlightNoticeId != null &&
                    (widget.highlightNoticeId == a.id ||
                        widget.highlightNoticeId == a.title);
                final isUnread = !_readNoticeIds.contains(a.id);
                final categoryLabel = _noticeCategoryLabel(a);
                return StaggeredEntrance(
                  index: index,
                  child: GlassCard(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _markNoticeRead(a.id);
                      showNoticeDetailDialog(context, a);
                    },
                    padding: const EdgeInsets.all(16),
                    borderRadius: 12,
                    colorSpec: AppTheme.cardSpecAt(isHighlighted ? 0 : index + 3),
                    borderColor: isHighlighted ? AppTheme.primaryBlue : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (isUnread)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryBlue,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isUrgent
                                          ? AppTheme.dangerLight
                                          : (isImportant
                                                ? AppTheme.terracottaLight
                                                : AppTheme.greenLight),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      a.priority.toUpperCase(),
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: isUrgent
                                            ? AppTheme.danger
                                            : (isImportant
                                                  ? AppTheme.terracotta
                                                  : AppTheme.greenDark),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surfaceAlt,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: AppTheme.line,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      categoryLabel,
                                      style: GoogleFonts.dmSans(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ),
                                  if (a.pinned)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.goldLight,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'PINNED',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.gold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                a.publishedDate,
                                style: GoogleFonts.dmSans(
                                  fontSize: 11,
                                  color: AppTheme.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
              const SizedBox(height: 8),
              Text(
                a.title,
                style: GoogleFonts.dmSans(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: AppTheme.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Issued by: ${a.publishedBy}',
                style: GoogleFonts.dmSans(
                  fontSize: 11.5,
                  color: AppTheme.greenDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                a.description,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: AppTheme.ink,
                  height: 1.5,
                ),
              ),
              if (a.imageList.isNotEmpty) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: buildNoticeHdImage(a.imageList.first),
                  ),
                ),
              ],
              if (a.imageList.isNotEmpty ||
                  a.attachment.trim().isNotEmpty ||
                  a.linkUrl.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (a.imageList.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.greenLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.image_outlined,
                              size: 13,
                              color: AppTheme.greenDark,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              a.imageList.length > 1
                                  ? '${a.imageList.length} Images'
                                  : 'HD Image',
                              style: GoogleFonts.dmSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.greenDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (a.attachment.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.terracottaLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 13,
                              color: AppTheme.terracotta,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              a.attachmentName.trim().isNotEmpty
                                  ? a.attachmentName.trim()
                                  : 'PDF Circular',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.terracotta,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (a.linkUrl.trim().isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.blueLight,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.link_rounded,
                              size: 13,
                              color: AppTheme.blue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Link',
                              style: GoogleFonts.dmSans(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'Tap to view full notice',
                    style: GoogleFonts.dmSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.greenDark,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 12,
                    color: AppTheme.greenDark,
                  ),
                ],
              ),
            ],
          ),
        ),
        );
      },
      ),
    );
  }


  // ==========================================================
  // TAB 11: DIGITAL IDENTITY CARD
  // ==========================================================
  Widget _buildIdCardTab(Member user) {
    final famUser = Repository.instance.currentFamilyMember;
    final isFamSession = famUser != null;
    final family = Repository.instance.familyMembersForHead(user.id);
    final pad = AppResponsive.pagePadding(context);

    final String sharePayload = isFamSession
        ? famUser.buildQrPayload(
            headId: user.id,
            headName: user.fullName,
            headNativePlace: user.nativePlace,
          )
        : 'SLPS-MEMBER:${user.id}:${user.fullName}:${user.bloodGroup}';
    final String shareName = isFamSession ? famUser.name : user.fullName;
    final String shareId = isFamSession ? famUser.id : user.id;
    final String shareSubtitle = isFamSession
        ? '${famUser.relation} • Head: ${user.fullName} (${user.id})'
        : (user.bloodGroup.isNotEmpty
              ? 'Role: ${user.role} • Blood Group: ${user.bloodGroup}'
              : 'Role: ${user.role}');

    return SingleChildScrollView(
      key: const PageStorageKey<String>('dashboard_overview_scroll'),
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        pad,
        pad,
        pad,
        AppResponsive.scrollBottomPadding(context, extra: 20),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            children: [
              // QR Code Visible Digital ID Card
              _buildIdCardFront(user),

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1B8E4B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () => QrShareService.shareQrToWhatsApp(
                    context,
                    qrPayload: sharePayload,
                    fullName: shareName,
                    id: shareId,
                    subtitle: shareSubtitle,
                    eyeColor: isFamSession
                        ? AppTheme.greenDark
                        : MemberRoleStyle.fromRole(user.role).accentColor,
                  ),
                  icon: const Icon(Icons.share_rounded, size: 17),
                  label: const Text('Share QR to WhatsApp'),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => showBrandedShareCardDialog(
                    context,
                    type: BrandedCardType.memberBadge,
                    title: shareName,
                    subtitle: isFamSession
                        ? '${famUser.relation} • Proud Member of SLPS Vapi'
                        : '${user.role} • Proud Member of SLPS Vapi',
                    badge: 'PROUD MEMBER OF SLPS VAPI',
                    footerNote: 'Saurashtra Leuva Patel Samaj, Vapi',
                  ),
                  icon: const Icon(Icons.workspace_premium_outlined, size: 17),
                  label: const Text('Share Member Badge to IG / FB'),
                ),
              ),
              const SizedBox(height: 20),
              Material(
                color: AppTheme.surfaceWhite,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Family Member QR Passes (${family.length})',
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                          if (!isFamSession)
                            TextButton.icon(
                              onPressed: () => setState(() => _selectedTab = 2),
                              icon: const Icon(
                                Icons.family_restroom_outlined,
                                size: 15,
                              ),
                              label: const Text('Manage'),
                            ),
                        ],
                      ),
                      if (family.isEmpty)
                        Text(
                          'No family profiles created yet. Create profiles in the Family section to generate individual QR passes.',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        )
                      else
                        ...family.map(
                          (f) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: ProfileAvatar(
                              photo: f.photo,
                              name: f.name,
                              radius: 16,
                              fallbackBgColor: AppTheme.terracottaLight,
                              fallbackTextColor: AppTheme.terracotta,
                            ),
                            title: Text(
                              f.name,
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                            subtitle: Text(
                              '${f.relation} • ${f.id}',
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppTheme.muted,
                              ),
                            ),
                            trailing: Icon(
                              Icons.qr_code_2_rounded,
                              size: 20,
                              color: AppTheme.greenDark,
                            ),
                            onTap: () =>
                                ProfileQrPassDialog.showForFamilyMember(
                                  context,
                                  familyMember: f,
                                  familyHead: user,
                                  onEdit: isFamSession
                                      ? null
                                      : () => _openEditFamilyMemberDialog(
                                          f,
                                          user,
                                        ),
                                ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildIdCardFront(Member user) {
    final famUser = Repository.instance.currentFamilyMember;
    final isFamSession = famUser != null;
    final idRoleStyle = MemberRoleStyle.fromRole(
      isFamSession ? famUser.role : user.role,
    );
    final qrData = isFamSession
        ? famUser.buildQrPayload(
            headId: user.id,
            headName: user.fullName,
            headNativePlace: user.nativePlace,
          )
        : 'SLPS-MEMBER:${user.id}:${user.fullName}:${user.bloodGroup}';
    final qrSize =
        (AppResponsive.isCompactPhone(context) ||
            AppResponsive.isShortScreen(context))
        ? 128.0
        : 140.0;
    return Container(
      key: const ValueKey('front'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: idRoleStyle.accentColor, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppTheme.ink.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/logo.webp',
                      height: 28,
                      width: 28,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'SLPS VAPI',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: idRoleStyle.accentColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: idRoleStyle.accentColor.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    isFamSession
                        ? '${famUser.isCommitteeRole ? "COMMITTEE MEMBER" : "FAMILY MEMBER"} • DIGITAL ID'
                        : '${idRoleStyle.badgeText} • DIGITAL ID',
                    style: GoogleFonts.dmSans(
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                      color: idRoleStyle.accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFC5D7EE)),
            ),
            child: QrImageView(
              data: qrData,
              version: QrVersions.auto,
              size: qrSize,
              eyeStyle: QrEyeStyle(
                eyeShape: QrEyeShape.square,
                color: idRoleStyle.accentColor,
              ),
              dataModuleStyle: const QrDataModuleStyle(
                dataModuleShape: QrDataModuleShape.square,
                color: Color(0xFF0D2246),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isFamSession ? famUser.name : user.fullName,
            style: GoogleFonts.dmSans(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          Text(
            isFamSession ? famUser.id : user.id,
            style: GoogleFonts.dmSans(
              fontSize: 12,
              color: idRoleStyle.accentColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            isFamSession
                ? '${famUser.relation} • Head: ${user.fullName} (${user.id})'
                : (user.bloodGroup.isNotEmpty
                      ? 'Blood Group: ${user.bloodGroup} • ${user.permanentAddress.city}'
                      : user.permanentAddress.city),
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }


  // ==========================================================
  // SHARED WIDGET HELPERS
  // ==========================================================
  Widget _buildDashboardModuleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required CardColorSpec colorSpec,
    required VoidCallback onTap,
  }) {
    return GlassCard(
      onTap: onTap,
      borderRadius: 16,
      enableBlur: false,
      tintColor: AppTheme.surfaceWhite,
      opacity: 0.96,
      borderColor: AppTheme.line,
      cornerWaveColor: AppTheme.royalBlue,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: SizedBox.expand(
        child: Center(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.blueTint,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppTheme.royalBlue.withValues(alpha: 0.18),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.royalBlue.withValues(alpha: 0.10),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(icon, color: AppTheme.royalBlue, size: 24),
              ),
              const SizedBox(height: 9),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  subtitle,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _buildProfileSectionCard({
    required String title,
    required List<Map<String, String>> rows,
    CardColorSpec? colorSpec,
  }) {
    final labelWidth = AppResponsive.isCompactPhone(context) ? 102.0 : 130.0;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 14,
      enableBlur: false,
      colorSpec: colorSpec ?? AppTheme.cardSpecAt(0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.dmSans(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          ...rows.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: labelWidth,
                    child: Text(
                      r['label']!,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppTheme.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      r['value']!,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

}

class _LiveEventScannerPage extends StatefulWidget {
  const _LiveEventScannerPage();

  @override
  State<_LiveEventScannerPage> createState() => _LiveEventScannerPageState();
}

class _LiveEventScannerPageState extends State<_LiveEventScannerPage> {
  bool _hasPopped = false;

  @override
  void initState() {
    super.initState();
    Repository.instance.addListener(_onRepoChanged);
  }

  @override
  void dispose() {
    Repository.instance.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (!mounted) return;
    if (Repository.instance.currentUser != null &&
        !Repository.instance.isUserCommitteeOrAdmin &&
        !_hasPopped) {
      _hasPopped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showGlassAlert(
            context,
            'Your scanner access was updated. Returning to Dashboard.',
            isError: true,
          );
          Navigator.of(context).pop();
        }
      });
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = Repository.instance.isUserAdmin;
    return Scaffold(
      backgroundColor: AppTheme.paper,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Event Attendance & Scanner',
              style: GoogleFonts.dmSans(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
            Text(
              isAdmin ? 'Administrator Portal' : 'Committee Member Portal',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isAdmin
                    ? AppTheme.gold
                    : AppTheme.primaryBlue,
              ),
            ),
          ],
        ),
        backgroundColor: AppTheme.surfaceWhite,
        elevation: 0,
        iconTheme: IconThemeData(color: AppTheme.ink),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppTheme.line, height: 1),
        ),
      ),
      body: EventsCardListView(isAdminMode: isAdmin),
    );
  }
}

class _BiodataPhotoCarousel extends StatefulWidget {
  final List<String> photos;
  final String name;

  const _BiodataPhotoCarousel({
    required this.photos,
    required this.name,
  });

  @override
  State<_BiodataPhotoCarousel> createState() => _BiodataPhotoCarouselState();
}

class _BiodataPhotoCarouselState extends State<_BiodataPhotoCarousel> {
  static const int _kLoopMultiplier = 1000;
  late final PageController _pageCtrl;
  int _currentIndex = 0;

  bool get _isInfinite => widget.photos.length > 1;

  @override
  void initState() {
    super.initState();
    final initialPage =
        _isInfinite ? widget.photos.length * (_kLoopMultiplier ~/ 2) : 0;
    _pageCtrl = PageController(initialPage: initialPage);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.photos.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 240,
            width: double.infinity,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pageCtrl,
                  itemCount: _isInfinite ? count * _kLoopMultiplier : count,
                  onPageChanged: (page) {
                    setState(() => _currentIndex = page % count);
                  },
                  itemBuilder: (_, page) {
                    final src = widget.photos[page % count];
                    return TrusteePhotoAvatar(
                      photo: src,
                      name: widget.name,
                      width: double.infinity,
                      height: 240,
                      borderRadius: 0,
                      fallbackBgColor: AppTheme.blueTint,
                      fallbackTextColor: AppTheme.royalBlue,
                      circleFallback: false,
                      fullResolution: true,
                    );
                  },
                ),
                if (_isInfinite) ...[
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / $count',
                        style: GoogleFonts.dmSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_isInfinite) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              count,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _currentIndex ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _currentIndex
                      ? AppTheme.royalBlue
                      : AppTheme.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
