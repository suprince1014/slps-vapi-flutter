import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../theme/app_theme.dart';
import '../../utils/launch_utils.dart';
import '../../utils/responsive.dart';
import '../../utils/text_formatters.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/member_hero_card.dart';
import '../../widgets/glass_toast.dart';
import '../../widgets/trustee_photo_avatar.dart';
import '../../widgets/profile_photo_picker_dialog.dart';
import '../../widgets/admin_entity_dialogs.dart';
import '../../widgets/auth_transition_overlay.dart';
import '../../widgets/admin_member_sandbox.dart';
import '../../widgets/family_qr_widgets.dart';
import '../../widgets/notice_dialogs.dart';
import '../../widgets/ads_upload_section.dart';
import '../../widgets/admin_social_settings_view.dart';
import '../../widgets/chief_admin_notifier_tab.dart';
import '../../widgets/samaj_social_feed_view.dart';
import '../../services/app_version_service.dart';
import '../../services/repository.dart';
import '../../services/fcm_service.dart';
import '../../models/member.dart';
import '../../models/dashboard_models.dart';
import '../dashboard/dashboard_screen.dart' show MemberRoleStyle;
import '../attendance/events_card_list_view.dart';
import '../auth/login_screen.dart';
import 'chief_admin_logs_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  final int initialTab;
  const AdminDashboardScreen({super.key, this.initialTab = 0});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _selectedTab;
  bool _isSigningOut = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _trusteeSearchQuery = '';
  String _ecosystemSearchQuery = '';
  String _selectedRoleFilter = 'All';
  String _selectedSortBy = 'ID';
  int _ecosystemSubTab = 0; // 0: Businesses, 1: Job Portal, 2: Matrimonial
  bool _isSyncingLive = false;
  Timer? _liveSyncTimer;
  bool _hasPoppedForRevocation = false;

  final Set<String> _verifyingMemberIds = {};
  final Set<String> _roleUpdatingMemberIds = {};
  final Set<String> _resettingPasswordMemberIds = {};
  final Set<String> _deletingAnnouncementIds = {};
  final Set<String> _deletingEcosystemIds = {};
  final Set<String> _removingTrusteeIds = {};

  Widget _buttonSpinner(Color color, {double size = 14, double strokeWidth = 2}) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: strokeWidth,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  final List<Map<String, dynamic>> _tabs = [
    {'title': 'Overview', 'icon': Icons.dashboard_outlined, 'activeIcon': Icons.dashboard},
    {'title': 'Members', 'icon': Icons.people_outline, 'activeIcon': Icons.people},
    {'title': 'Events & Scanner', 'icon': Icons.qr_code_scanner_outlined, 'activeIcon': Icons.qr_code_scanner},
    {'title': 'Approvals', 'icon': Icons.fact_check_outlined, 'activeIcon': Icons.fact_check},
    {'title': 'Notice Board', 'icon': Icons.campaign_outlined, 'activeIcon': Icons.campaign},
    {'title': 'Ecosystem', 'icon': Icons.store_outlined, 'activeIcon': Icons.store},
    {'title': 'Trustees', 'icon': Icons.account_balance_outlined, 'activeIcon': Icons.account_balance},
    {'title': 'Settings', 'icon': Icons.settings_outlined, 'activeIcon': Icons.settings},
    {'title': 'Manage Ads', 'icon': Icons.ad_units_outlined, 'activeIcon': Icons.ad_units},
    {'title': 'Social Media (FB & IG)', 'icon': Icons.hub_outlined, 'activeIcon': Icons.hub},
    {'title': 'Samaj Social Feed', 'icon': Icons.public_outlined, 'activeIcon': Icons.public},
    {'title': 'Notifier', 'icon': Icons.notifications_active_outlined, 'activeIcon': Icons.notifications_active},
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab.clamp(0, _tabs.length - 1);
    WidgetsBinding.instance.addObserver(this);
    Repository.instance.addListener(_onRepoChanged);
    _syncMembersInBackground();
    FcmService.instance.syncTokenWithBackend();
    AppVersionService.instance.checkForUpdate();
    _liveSyncTimer = Timer.periodic(
      const Duration(seconds: 25),
      (_) => _syncLiveInBackground(),
    );
  }

  Future<void> _syncMembersInBackground() async {
    await Repository.instance.syncWithGoogleSheetsIfStale(
      minInterval: const Duration(seconds: 10),
    );
  }

  Future<void> _syncLiveInBackground() async {
    if (_isSyncingLive || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _isSyncingLive = true;
    try {
      if (Repository.instance.currentUser != null) {
        await Repository.instance.refreshCurrentUserLive();
      }
      await Repository.instance.syncWithGoogleSheetsIfStale(
        minInterval: const Duration(seconds: 20),
      );
    } finally {
      _isSyncingLive = false;
    }
  }

  void _onRepoChanged() {
    if (!mounted) return;
    final user = Repository.instance.currentUser;
    if (user != null &&
        !Repository.instance.isAdminSession &&
        !Repository.instance.isUserAdmin &&
        !_hasPoppedForRevocation) {
      _hasPoppedForRevocation = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showGlassAlert(
            context,
            'Your Admin access was changed. Returning to Member Dashboard.',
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncLiveInBackground();
    }
  }

  @override
  void dispose() {
    _liveSyncTimer?.cancel();
    Repository.instance.removeListener(_onRepoChanged);
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _makePhoneCall(String phone) => launchPhoneCall(context, phone);

  Future<void> _sendEmail(String email) => launchEmailCompose(context, email);

  void _showAddMemberModal() {
    _showMemberFormModal(member: null);
  }

  void _showEditMemberModal(Member member) {
    _showMemberFormModal(member: member);
  }

  void _showMemberFormModal({Member? member}) {
    showAdminFullMemberEditorSheet(
      context,
      member: member,
      onSaved: (saved, isEdit) {
        if (!mounted) return;
        setState(() {});
        showGlassAlert(
          context,
          isEdit
              ? 'Updated ${saved.fullName} successfully!'
              : 'Added ${saved.fullName} successfully!',
        );
      },
    );
  }

  void _showMemberFamilySheet(Member member) {
    showAdminMemberFamilySheet(
      context,
      member: member,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _showBroadcastModal({AnnouncementItem? editingNotice}) {
    showAdminNoticeEditorSheet(
      context,
      editingNotice: editingNotice,
      onSaved: () {
        if (mounted) setState(() {});
      },
    );
  }

  void _confirmDeleteMember(Member member) {
    bool isDeleting = false;
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceWhite,
          insetPadding: AppResponsive.dialogInsetPadding(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppTheme.danger, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Remove Member Record?',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 16.5, color: AppTheme.ink),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to remove ${member.fullName} (${member.id}) from the official community directory? This will delete the record from the database and cannot be undone.',
                style: GoogleFonts.dmSans(fontSize: 13, height: 1.45, color: AppTheme.muted),
              ),
              if (errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.danger.withOpacity(0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline_rounded, size: 16, color: AppTheme.danger),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: isDeleting ? null : () => Navigator.of(ctx).pop(),
              child: Text('Cancel', style: GoogleFonts.dmSans(color: AppTheme.muted, fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              onPressed: isDeleting
                  ? null
                  : () async {
                      setDialogState(() {
                        isDeleting = true;
                        errorMessage = null;
                      });
                      final messenger = ScaffoldMessenger.of(context);
                      final result = await Repository.instance.adminDeleteMember(member.id);
                      if (result['success'] == true) {
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                        }
                        if (!mounted) return;
                        setState(() {});
                        showGlassAlertWithMessenger(
                          messenger,
                          'Deleted ${member.fullName} from database.',
                        );
                      } else {
                        if (!ctx.mounted) return;
                        setDialogState(() {
                          isDeleting = false;
                          errorMessage = result['message']?.toString() ??
                              'Failed to delete member from database.';
                        });
                      }
                    },
              child: isDeleting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text('Delete Record'),
            ),
          ],
        ),
      ),
    );
  }

  void _showSummaryReportDialog() {
    final allMembers = Repository.instance.allMembers;
    final total = allMembers.length;
    final verified = allMembers.where((m) => m.verified).length;
    final pending = total - verified;
    final trustees = allMembers.where((m) => m.isTrusteeRole).length;
    final committee = allMembers.where((m) => m.isCommitteeRole).length;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(color: AppTheme.greenLight, borderRadius: BorderRadius.circular(6)),
              child: Icon(Icons.assessment_outlined, color: AppTheme.greenDark, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'System Audit Summary',
                style: GoogleFonts.dmSans(fontSize: 16.5, fontWeight: FontWeight.w700, color: AppTheme.ink),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: AppResponsive.dialogContentWidth(ctx, maxWidth: 460),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Saurashtra Leuva Patel Samaj Vapi — Executive Audit',
                  style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
                ),
                const SizedBox(height: 12),
                _buildSummaryRow('Total Registered Members', '$total'),
                _buildSummaryRow('Verified Life Members', '$verified (${((verified / (total > 0 ? total : 1)) * 100).toInt()}%)'),
                _buildSummaryRow('Pending Verification Requests', '$pending'),
                _buildSummaryRow('Board of Trustees', '$trustees'),
                _buildSummaryRow('Managing Committee Members', '$committee'),
                _buildSummaryRow('Registered Businesses', '${Repository.instance.businesses.length}'),
                _buildSummaryRow('Active Job Resumes', '${Repository.instance.jobs.length}'),
                _buildSummaryRow('Matrimonial Candidates', '${Repository.instance.matrimonialProfiles.length}'),
                Divider(color: AppTheme.line, height: 18),
                Text(
                  'Data Source: Local persistent store (Repository v2.6). All updates sync immediately across sessions.',
                  style: GoogleFonts.dmSans(fontSize: 11, fontStyle: FontStyle.italic, color: AppTheme.muted),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: GoogleFonts.dmSans(color: AppTheme.greenDark, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: GoogleFonts.dmSans(fontSize: 12.5, color: AppTheme.ink)),
          ),
          const SizedBox(width: 8),
          Text(value, style: GoogleFonts.dmSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.greenDark)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.themeModeNotifier,
      builder: (context, _, _) {
        final allMembers = Repository.instance.allMembers;
    final totalCount = allMembers.length;
    final verifiedCount = allMembers.where((m) => m.verified).length;
    final unverifiedCount = totalCount - verifiedCount;
    final trusteeCount = allMembers.where((m) => m.isTrusteeRole).length;
    final committeeCount = allMembers.where((m) => m.isCommitteeRole).length;
    final adminCount = allMembers.where((m) => m.isAdminRole).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        final showSideRail = screenWidth >= 800;
        const sideRailWidth = 240.0;
        final bodyWidth = showSideRail ? screenWidth - sideRailWidth : screenWidth;
        final isMobile = bodyWidth < 600;
        final isTablet = bodyWidth >= 600 && bodyWidth < 1024;
        final isDesktop = bodyWidth >= 1024;

        final mainContent = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: _buildSelectedTab(
              allMembers: allMembers,
              totalCount: totalCount,
              verifiedCount: verifiedCount,
              unverifiedCount: unverifiedCount,
              trusteeCount: trusteeCount,
              committeeCount: committeeCount,
              adminCount: adminCount,
              isMobile: isMobile,
              isTablet: isTablet,
              isDesktop: isDesktop,
            ),
          ),
        );

        return ColoredBox(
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
          drawer: showSideRail
              ? null
              : Drawer(
                  backgroundColor: AppTheme.paper,
                  child: SafeArea(
                    child: _buildAdminSidePanel(
                      totalCount: totalCount,
                      unverifiedCount: unverifiedCount,
                      inDrawer: true,
                    ),
                  ),
                ),
          // 1. TOP APP BAR MATCHING USER DASHBOARD
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(64),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F8FE).withValues(alpha: 0.88),
                border: Border(bottom: BorderSide(color: AppTheme.line, width: 1)),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      if (!showSideRail)
                        IconButton(
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                          icon: Icon(Icons.menu_rounded, size: 22, color: AppTheme.ink),
                          tooltip: 'Open Admin Side Panel',
                          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        )
                      else if (Navigator.of(context).canPop())
                        IconButton(
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppTheme.ink),
                          tooltip: 'Return to User Dashboard',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      Image.asset(
                        'assets/images/logo.webp',
                        height: 32,
                        width: 32,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(color: AppTheme.greenDark, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: const Text('SLPS', style: TextStyle(color: Colors.white, fontSize: 8)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'SLPS VAPI',
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.dmSans(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.ink,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: AppTheme.greenDark,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'ADMIN',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              'Admin • ${_tabs[_selectedTab]['title']}',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppTheme.green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                          icon: Icon(Icons.more_vert, size: 20, color: AppTheme.ink),
                          tooltip: 'More Admin Options',
                          onSelected: (val) {
                            if (val == 'summary') {
                              _showSummaryReportDialog();
                            } else if (val == 'refresh') {
                              setState(() {});
                              showGlassAlert(context, 'Records synchronized from system store.');
                            }
                          },
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'summary',
                              child: Row(
                                children: [
                                  Icon(Icons.analytics_outlined, size: 18, color: AppTheme.ink),
                                  SizedBox(width: 8),
                                  Text('System Summary'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'refresh',
                              child: Row(
                                children: [
                                  Icon(Icons.refresh_rounded, size: 18, color: AppTheme.ink),
                                  SizedBox(width: 8),
                                  Text('Refresh Local Cache'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      IconButton(
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        icon: Icon(Icons.logout, size: 19, color: AppTheme.danger),
                        tooltip: 'Exit Admin Portal',
                        onPressed: () async {
                          if (_isSigningOut) return;
                          final nav = Navigator.of(context);
                          if (nav.canPop()) {
                            await Repository.instance.logoutAdmin();
                            if (mounted) nav.pop();
                            return;
                          }
                          setState(() => _isSigningOut = true);
                          unawaited(
                            FcmService.instance
                                .unregisterCurrentToken()
                                .catchError((_) {}),
                          );
                          await Future.wait([
                            Repository.instance.logoutAdmin(),
                            AuthTransitionOverlay.playConfirm(
                              context,
                              title: 'Signed Out Safely',
                              subtitle: 'Goodbye, Chief Admin • Closing Session...',
                              isSignOut: true,
                            ),
                          ]);
                          if (!mounted) return;
                          nav.pushAndRemoveUntil(
                            PageRouteBuilder(
                              transitionDuration:
                                  const Duration(milliseconds: 300),
                              pageBuilder: (_, _, _) => const LoginScreen(),
                              transitionsBuilder: (_, anim, _, child) =>
                                  FadeTransition(
                                    opacity: CurvedAnimation(
                                      parent: anim,
                                      curve: Curves.easeOutCubic,
                                    ),
                                    child: child,
                                  ),
                            ),
                            (route) => false,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          body: ReflectiveBlueBackdrop(
            child: SafeArea(
            top: false,
            bottom: false,
            child: showSideRail
                ? Row(
                    children: [
                      SizedBox(
                        width: sideRailWidth,
                        child: Material(
                          color: AppTheme.surfaceWhite,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(right: BorderSide(color: AppTheme.line, width: 1)),
                            ),
                            child: _buildAdminSidePanel(
                              totalCount: totalCount,
                              unverifiedCount: unverifiedCount,
                              inDrawer: false,
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: mainContent),
                    ],
                  )
                : mainContent,
          ),
          ),
          floatingActionButton: _selectedTab == 7
              ? null
              : FloatingActionButton(
                  backgroundColor: AppTheme.greenDark,
                  foregroundColor: AppTheme.onPrimary,
                  elevation: 3,
                  tooltip: 'Add Member',
                  onPressed: _showAddMemberModal,
                  child: const Icon(Icons.person_add_rounded, size: 22),
                ),
        ),
        ),
        ),
        );
      },
    );
      },
    );
  }

  Widget _buildSelectedTab({
    required List<Member> allMembers,
    required int totalCount,
    required int verifiedCount,
    required int unverifiedCount,
    required int trusteeCount,
    required int committeeCount,
    required int adminCount,
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
  }) {
    switch (_selectedTab) {
      case 0:
        return _buildOverviewTab(
          total: totalCount,
          verified: verifiedCount,
          unverified: unverifiedCount,
          trustees: trusteeCount,
          committee: committeeCount,
          admins: adminCount,
          isMobile: isMobile,
          isTablet: isTablet,
          isDesktop: isDesktop,
        );
      case 1:
        return _buildMembersDirectoryTab(allMembers, isMobile);
      case 2:
        return const EventsCardListView(isAdminMode: true);
      case 3:
        return _buildApprovalsQueueTab(allMembers, isMobile);
      case 4:
        return _buildAnnouncementsTab(isMobile);
      case 5:
        return _buildModulesOverviewTab(isMobile);
      case 6:
        return _buildTrusteesTab(isMobile);
      case 7:
        return ChiefAdminSettingsTab(isMobile: isMobile);
      case 8:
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
      case 9:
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
      case 10:
        return const SamajSocialFeedView();
      case 11:
        return const ChiefAdminNotifierTab();
      default:
        return _buildOverviewTab(
          total: totalCount,
          verified: verifiedCount,
          unverified: unverifiedCount,
          trustees: trusteeCount,
          committee: committeeCount,
          admins: adminCount,
          isMobile: isMobile,
          isTablet: isTablet,
          isDesktop: isDesktop,
        );
    }
  }

  Widget _buildAdminSidePanel({
    required int totalCount,
    required int unverifiedCount,
    required bool inDrawer,
  }) {
    final roleStyle = MemberRoleStyle.fromRole(
      Repository.instance.isChiefAdmin ? 'chief_admin' : 'Admin',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: roleStyle.gradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: roleStyle.avatarBgColor,
                child: Text(
                  'SLPS',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: roleStyle.avatarTextColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Admin Panel',
                      style: GoogleFonts.dmSans(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: roleStyle.nameColor,
                      ),
                    ),
                    Text(
                      'SLPS-ADMIN-01 • Vapi',
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        color: roleStyle.idColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
          child: Text(
            'ADMIN SECTIONS',
            style: GoogleFonts.dmSans(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
              color: AppTheme.muted,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            itemCount: _tabs.length,
            itemBuilder: (context, index) {
              if ((index == 7 || index == 11) && !Repository.instance.isChiefAdmin) {
                return const SizedBox.shrink();
              }
              final tab = _tabs[index];
              final isSelected = _selectedTab == index;

              int? badgeCount;
              if (index == 1) badgeCount = totalCount;
              if (index == 3 && unverifiedCount > 0) badgeCount = unverifiedCount;
              if (index == 4) badgeCount = Repository.instance.announcements.length;
              if (index == 6) badgeCount = Repository.instance.trustees.length;
              if (index == 7 && Repository.instance.suspiciousLogCount > 0) {
                badgeCount = Repository.instance.suspiciousLogCount;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: isSelected ? AppTheme.greenDark : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      if (inDrawer) {
                        Navigator.of(context).pop();
                      }
                      setState(() => _selectedTab = index);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? tab['activeIcon'] : tab['icon'],
                            size: 18,
                            color: isSelected ? Colors.white : AppTheme.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              tab['title'],
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                color: isSelected ? Colors.white : AppTheme.ink,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (badgeCount != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : AppTheme.surfaceAlt,
                                borderRadius: BorderRadius.circular(8),
                                border: isSelected
                                    ? null
                                    : Border.all(color: AppTheme.line),
                              ),
                              child: Text(
                                '$badgeCount',
                                style: GoogleFonts.dmSans(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? Colors.white
                                      : AppTheme.ink,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (!Repository.instance.isChiefAdmin) ...[
          Divider(color: AppTheme.line, height: 1),
          ListTile(
            dense: true,
            leading: Icon(Icons.arrow_back_rounded, size: 18, color: AppTheme.ink),
            title: Text(
              'User Dashboard',
              style: GoogleFonts.dmSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.ink,
              ),
            ),
            onTap: () {
              if (inDrawer) {
                Navigator.of(context).pop();
              }
              Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }

  // ==========================================
  // TAB 1: OVERVIEW
  // ==========================================
  Widget _buildOverviewTab({
    required int total,
    required int verified,
    required int unverified,
    required int trustees,
    required int committee,
    required int admins,
    required bool isMobile,
    required bool isTablet,
    required bool isDesktop,
  }) {
    final roleStyle = MemberRoleStyle.fromRole(
      Repository.instance.isChiefAdmin ? 'chief_admin' : 'Admin',
    );

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.only(
        left: AppResponsive.pagePadding(context),
        right: AppResponsive.pagePadding(context),
        top: 16,
        bottom: AppResponsive.scrollBottomPadding(context, extra: 30),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Admin Executive Welcome Card matching User Dashboard
          MemberHeroCard(
            name: Repository.instance.isChiefAdmin
                ? 'Saurashtra Leuva Patel Samaj Vapi'
                : (Repository.instance.currentUser?.fullName ??
                    'Saurashtra Leuva Patel Samaj Vapi'),
            memberId: Repository.instance.isChiefAdmin
                ? 'SLPS-CHIEF-ADMIN • Vapi'
                : '${Repository.instance.currentUser?.id ?? "ADMIN"} • Admin Portal',
            subtitle: Repository.instance.isChiefAdmin
                ? 'Since 2005 • Chief Administrative Portal'
                : 'Live Sync Active • All Community Records',
            badgeText: Repository.instance.isChiefAdmin ? 'CHIEF ADMIN' : 'ADMIN',
            photo: Repository.instance.isChiefAdmin
                ? ''
                : (Repository.instance.currentUser?.avatar ?? ''),
            avatarLabel: 'SLPS',
            roleStyle: roleStyle,
          ),
          const SizedBox(height: 18),

          // Key Metrics Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'COMMUNITY PORTAL METRICS',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Live State',
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Responsive Metric Cards
          _buildResponsiveMetricGrid(
            total: total,
            verified: verified,
            unverified: unverified,
            leadership: trustees + committee,
            isMobile: isMobile,
            isDesktop: isDesktop,
          ),
          const SizedBox(height: 20),

          // Quick Actions
          Text(
            'ADMINISTRATIVE ACTIONS',
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          _buildResponsiveActionCards(isMobile),
          const SizedBox(height: 20),

          // Community Registry
          Text(
            Repository.instance.isChiefAdmin
                ? 'COMMUNITY REGISTRY'
                : 'GOVERNANCE & COMMUNITY REGISTRY',
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 10),
          _buildDemographicsRow(
            total: total,
            verified: verified,
            trustees: trustees,
            committee: committee,
            admins: admins,
            isMobile: isMobile,
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildResponsiveMetricGrid({
    required int total,
    required int verified,
    required int unverified,
    required int leadership,
    required bool isMobile,
    required bool isDesktop,
  }) {
    final cards = [
      _buildMetricCard('Total Members', '$total', 'Community Roster', Icons.people_alt_rounded, AppTheme.greenDark, AppTheme.greenLight, () => setState(() => _selectedTab = 1)),
      _buildMetricCard('Verified Members', '$verified', '${((verified / (total > 0 ? total : 1)) * 100).toInt()}% Verified', Icons.verified_rounded, const Color(0xFF2E7D32), const Color(0xFFE8F5E9), () {
        setState(() {
          _selectedRoleFilter = 'Verified';
          _selectedTab = 1;
        });
      }),
      _buildMetricCard('Pending Approvals', '$unverified', unverified > 0 ? 'Action Needed' : 'All Clear', Icons.pending_actions_rounded, unverified > 0 ? AppTheme.terracotta : AppTheme.green, unverified > 0 ? AppTheme.terracottaLight : AppTheme.greenLight, () => setState(() => _selectedTab = 3)),
      _buildMetricCard('Board & Committee', '$leadership', 'Leadership', Icons.account_balance_rounded, AppTheme.gold, AppTheme.goldLight, () {
        setState(() {
          _selectedRoleFilter = 'Trustee';
          _selectedTab = 1;
        });
      }),
    ];

    if (isDesktop) {
      return Row(
        children: cards.map((c) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: c))).toList(),
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 10),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildMetricCard(String title, String value, String subtitle, IconData icon, Color color, Color bg, VoidCallback onTap) {
    final spec = AppTheme.cardSpecAt(title.hashCode.abs());
    return GlassCard(
      onTap: onTap,
      borderRadius: 12,
      enableBlur: false,
      colorSpec: spec,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
                child: Icon(icon, color: color, size: 18),
              ),
              Text(
                value,
                style: GoogleFonts.dmSans(fontSize: 22, fontWeight: FontWeight.w700, color: AppTheme.ink),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: GoogleFonts.dmSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.ink)),
          const SizedBox(height: 1),
          Text(subtitle, style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted)),
        ],
      ),
    );
  }

  Widget _buildResponsiveActionCards(bool isMobile) {
    final actions = [
      _buildActionButton(Icons.person_add_alt_1_rounded, 'Add Member', 'New verified record', AppTheme.greenDark, _showAddMemberModal),
      _buildActionButton(Icons.qr_code_scanner_rounded, 'Events & Scanner', 'Create events & check-in', const Color(0xFF1E3A8A), () => setState(() => _selectedTab = 2)),
      _buildActionButton(Icons.campaign_rounded, 'Broadcast Notice', 'Publish to all members', AppTheme.terracotta, _showBroadcastModal),
      _buildActionButton(Icons.checklist_rtl_rounded, 'Review Approvals', 'Check pending queue', AppTheme.blue, () => setState(() => _selectedTab = 3)),
    ];

    if (!isMobile) {
      return Row(
        children: actions.map((a) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: a))).toList(),
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: actions[0]),
              const SizedBox(width: 10),
              Expanded(child: actions[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: actions[2]),
              const SizedBox(width: 10),
              Expanded(child: actions[3]),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildActionButton(IconData icon, String label, String subtitle, Color color, VoidCallback onTap) {
    final spec = AppTheme.cardSpecAt(label.hashCode.abs() + 2);
    return GlassCard(
      onTap: onTap,
      borderRadius: 12,
      enableBlur: false,
      colorSpec: spec,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      child: Center(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.ink),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDemographicsRow({
    required int total,
    required int verified,
    required int trustees,
    required int committee,
    required int admins,
    required bool isMobile,
  }) {
    final allMembers = Repository.instance.allMembers;
    final Map<String, int> bloodGroups = {};
    for (var m in allMembers) {
      final bg = m.bloodGroup.trim();
      if (bg.isNotEmpty) {
        bloodGroups[bg] = (bloodGroups[bg] ?? 0) + 1;
      }
    }

    final roleCard = Container(
      padding: const EdgeInsets.all(16),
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
              Icon(Icons.group_work_outlined, size: 17, color: AppTheme.greenDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Governance Roles',
                  style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildRoleProgressRow('General Members', total - trustees - committee - admins, total, AppTheme.greenDark),
          _buildRoleProgressRow('Managing Committee', committee, total, const Color(0xFF1E3A8A)),
          _buildRoleProgressRow('Board of Trustees', trustees, total, const Color(0xFF991B1B)),
          _buildRoleProgressRow('System Administrators', admins, total, const Color(0xFFD97706)),
        ],
      ),
    );

    final bloodCard = Container(
      padding: const EdgeInsets.all(16),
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
              Icon(Icons.bloodtype_outlined, size: 17, color: AppTheme.danger),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Blood Donors Ready',
                  style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: bloodGroups.entries.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.paper,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.key,
                      style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 12, color: AppTheme.danger),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: AppTheme.dangerLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${e.value}',
                        style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.danger),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );

    if (Repository.instance.isChiefAdmin) {
      return bloodCard;
    }
    if (isMobile) {
      return Column(
        children: [
          roleCard,
          const SizedBox(height: 10),
          bloodCard,
        ],
      );
    } else {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: roleCard),
          const SizedBox(width: 12),
          Expanded(child: bloodCard),
        ],
      );
    }
  }

  Widget _buildRoleProgressRow(String title, int count, int total, Color color) {
    final pct = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(title, style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.ink)),
              ),
              const SizedBox(width: 8),
              Text('$count', style: GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: pct.toDouble(),
            backgroundColor: AppTheme.paper,
            color: color,
            minHeight: 5,
            borderRadius: BorderRadius.circular(3),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: MEMBER MASTER DIRECTORY
  // ==========================================
  List<Member> _filteredDirectoryMembers(List<Member> allMembers) {
    final filtered = allMembers.where((m) {
      if (_searchQuery.trim().isNotEmpty && !m.matchesSearch(_searchQuery)) {
        return false;
      }
      if (_selectedRoleFilter != 'All') {
        if (_selectedRoleFilter == 'Verified' && !m.verified) return false;
        if (_selectedRoleFilter == 'Pending' && m.verified) return false;
        if (_selectedRoleFilter == 'Trustee' && !m.isTrusteeRole) return false;
        if (_selectedRoleFilter == 'Committee' && !m.isCommitteeRole) return false;
        if (_selectedRoleFilter == 'Admin' && !m.isAdminRole) return false;
      }
      return true;
    }).toList();

    if (_selectedSortBy == 'Name') {
      filtered.sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));
    } else if (_selectedSortBy == 'ID') {
      filtered.sort((a, b) => a.id.compareTo(b.id));
    }

    return filtered;
  }

  Widget _buildMembersDirectoryTab(List<Member> allMembers, bool isMobile) {
    final filtered = _filteredDirectoryMembers(allMembers);

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 20,
            vertical: 10,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      style: GoogleFonts.dmSans(fontSize: 13, color: AppTheme.ink),
                      decoration: InputDecoration(
                        hintText: 'Search members by name, ID, phone, village…',
                        hintStyle: GoogleFonts.dmSans(fontSize: 12.5, color: AppTheme.muted),
                        prefixIcon: Icon(Icons.search, size: 19, color: AppTheme.muted),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 17),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppTheme.paper,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.line)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.line)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: AppTheme.greenDark, width: 1.5)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.paper,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.line),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedSortBy,
                        items: ['Name', 'ID']
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text('Sort: $s', style: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w600)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedSortBy = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', 'Verified', 'Pending', 'Trustee', 'Committee', 'Admin'].map((filter) {
                    final isSelected = _selectedRoleFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        selected: isSelected,
                        label: Text(filter),
                        labelStyle: GoogleFonts.dmSans(
                          fontSize: 11.5,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppTheme.ink,
                        ),
                        selectedColor: AppTheme.greenDark,
                        backgroundColor: AppTheme.paper,
                        checkmarkColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                          side: BorderSide(color: isSelected ? AppTheme.greenDark : AppTheme.line),
                        ),
                        onSelected: (val) => setState(() => _selectedRoleFilter = filter),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 14 : 20,
            vertical: 6,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Showing ${filtered.length} of ${allMembers.length} community records',
                style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted, fontWeight: FontWeight.w500),
              ),
              if (_selectedRoleFilter != 'All' || _searchQuery.isNotEmpty)
                InkWell(
                  onTap: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                      _selectedRoleFilter = 'All';
                    });
                  },
                  child: Text(
                    'Clear filters',
                    style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.terracotta, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.person_search_rounded, size: 44, color: AppTheme.muted),
                      const SizedBox(height: 10),
                      Text(
                        'No matching community records found.',
                        style: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.ink),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Try clearing search filters or add a new member record.',
                        style: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(
                    left: AppResponsive.pagePadding(context),
                    right: AppResponsive.pagePadding(context),
                    top: 4,
                    bottom: AppResponsive.scrollBottomPadding(context, extra: 84),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final m = filtered[index];
                    return _buildMemberMasterCard(m, isMobile);
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMemberMasterCard(Member m, bool isMobile) {
    final roleStyle = MemberRoleStyle.fromRole(m.role);

    return Material(
      color: AppTheme.surfaceWhite,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _showFullMemberProfileDialog(m),
        child: Container(
          padding: EdgeInsets.all(isMobile ? 12 : 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.line),
          ),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProfileAvatar(
                photo: m.avatar,
                name: m.fullName,
                radius: 20,
                fallbackBgColor: roleStyle.accentColor.withValues(alpha: 0.14),
                fallbackTextColor: roleStyle.accentColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            m.fullName,
                            style: GoogleFonts.dmSans(
                              fontSize: isMobile ? 14.5 : 15.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.ink,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (m.verified)
                          const Icon(Icons.verified, size: 15, color: Color(0xFF2E7D32))
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppTheme.terracottaLight,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: AppTheme.terracottaBorder, width: 0.8),
                            ),
                            child: Text(
                              'Pending',
                              style: GoogleFonts.dmSans(fontSize: 8.5, fontWeight: FontWeight.w700, color: AppTheme.terracotta),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppTheme.paper,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Text(
                            m.id,
                            style: GoogleFonts.dmSans(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppTheme.ink),
                          ),
                        ),
                        Builder(
                          builder: (_) {
                            final currentCanonical = Member.normalizeRole(
                              m.role,
                              membershipType: m.membershipType,
                            );
                            final isLockedAdmin = !Repository.instance.isChiefAdmin &&
                                (currentCanonical == 'Admin' || m.isChiefAdminMember);
                            final allowedItems = Repository.instance.assignableRoles;

                            if (isLockedAdmin) {
                              return Tooltip(
                                message: 'Only Chief Admin (SLPS) can modify Admin roles',
                                child: Container(
                                  height: 22,
                                  padding: const EdgeInsets.symmetric(horizontal: 7),
                                  decoration: BoxDecoration(
                                    color: roleStyle.accentColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: roleStyle.accentColor.withValues(alpha: 0.4),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.lock_outline,
                                        size: 11,
                                        color: roleStyle.accentColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Admin',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          color: roleStyle.accentColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            final dropdownValues = allowedItems.contains(currentCanonical)
                                ? allowedItems
                                : [currentCanonical, ...allowedItems];

                            return Container(
                              height: 22,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              decoration: BoxDecoration(
                                color: roleStyle.accentColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: roleStyle.accentColor.withValues(alpha: 0.4),
                                  width: 0.8,
                                ),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: currentCanonical,
                                  dropdownColor: AppTheme.surfaceWhite,
                                  isDense: true,
                                  icon: _roleUpdatingMemberIds.contains(m.id)
                                      ? Padding(
                                          padding: const EdgeInsets.only(left: 4),
                                          child: _buttonSpinner(
                                            roleStyle.accentColor,
                                            size: 11,
                                            strokeWidth: 1.8,
                                          ),
                                        )
                                      : Icon(
                                          Icons.arrow_drop_down,
                                          size: 16,
                                          color: roleStyle.accentColor,
                                        ),
                                  style: GoogleFonts.dmSans(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    color: roleStyle.accentColor,
                                  ),
                                  items: dropdownValues
                                      .map(
                                        (r) => DropdownMenuItem(
                                          value: r,
                                          child: Text(r),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: _roleUpdatingMemberIds.contains(m.id)
                                      ? null
                                      : (newRole) async {
                                          if (newRole != null &&
                                              newRole != currentCanonical) {
                                            setState(() =>
                                                _roleUpdatingMemberIds.add(m.id));
                                            try {
                                              final res = await Repository.instance
                                                  .adminChangeMemberRole(
                                                      m.id, newRole);
                                              if (mounted) {
                                                final ok = res['success'] == true;
                                                showGlassAlert(
                                                  context,
                                                  ok
                                                      ? 'Updated ${m.fullName}\'s role to $newRole'
                                                      : (res['message']
                                                              ?.toString() ??
                                                          'Unable to update role.'),
                                                  isError: !ok,
                                                  duration:
                                                      const Duration(seconds: 2),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() =>
                                                    _roleUpdatingMemberIds
                                                        .remove(m.id));
                                              }
                                            }
                                          }
                                        },
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.paper,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                _buildInfoTag(Icons.location_on_outlined, m.nativePlace.isNotEmpty ? m.nativePlace : 'Native N/A'),
                _buildInfoTag(
                  Icons.bloodtype_outlined,
                  m.bloodGroup.isNotEmpty ? 'Blood: ${m.bloodGroup}' : 'Blood: N/A',
                ),
                _buildInfoTag(Icons.work_outline, m.occupation.isNotEmpty ? m.occupation : 'Business / Service'),
                if (m.membershipType.isNotEmpty)
                  _buildInfoTag(Icons.card_membership_outlined, m.membershipType),
              ],
            ),
          ),
          const SizedBox(height: 6),

          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              if (m.phone.isNotEmpty)
                InkWell(
                  onTap: () => _makePhoneCall(m.phone),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.greenLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.phone, size: 12, color: AppTheme.greenDark),
                        const SizedBox(width: 3),
                        Text(
                          m.phone,
                          style: GoogleFonts.dmSans(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.greenDark),
                        ),
                      ],
                    ),
                  ),
                ),
              if (m.email.isNotEmpty)
                InkWell(
                  onTap: () => _sendEmail(m.email),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.blueLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.email_outlined, size: 12, color: AppTheme.blue),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 150),
                          child: Text(
                            m.email,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.blue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: _verifyingMemberIds.contains(m.id)
                    ? _buttonSpinner(
                        m.verified ? AppTheme.muted : AppTheme.greenDark,
                        size: 12,
                        strokeWidth: 1.8,
                      )
                    : Icon(
                        m.verified ? Icons.cancel_outlined : Icons.check_circle_outline,
                        size: 13,
                        color: m.verified ? AppTheme.muted : AppTheme.greenDark,
                      ),
                label: Text(
                  _verifyingMemberIds.contains(m.id)
                      ? (m.verified ? 'Updating...' : 'Verifying...')
                      : (m.verified ? 'Unverify' : 'Verify'),
                  style: GoogleFonts.dmSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: m.verified ? AppTheme.muted : AppTheme.greenDark,
                  ),
                ),
                onPressed: _verifyingMemberIds.contains(m.id)
                    ? null
                    : () async {
                        setState(() => _verifyingMemberIds.add(m.id));
                        try {
                          await Repository.instance.adminToggleMemberVerification(m.id, !m.verified);
                        } finally {
                          if (mounted) {
                            setState(() => _verifyingMemberIds.remove(m.id));
                          }
                        }
                      },
              ),
              Builder(
                builder: (context) {
                  final famCount = Repository.instance.familyCountForHead(m.id);
                  return TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      Icons.family_restroom_outlined,
                      size: 13,
                      color: AppTheme.terracotta,
                    ),
                    label: Text(
                      famCount > 0 ? 'Family ($famCount)' : 'Family',
                      style: GoogleFonts.dmSans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.terracotta,
                      ),
                    ),
                    onPressed: () => _showMemberFamilySheet(m),
                  );
                },
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.edit_outlined, size: 13, color: AppTheme.blue),
                label: Text('Edit', style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.blue)),
                onPressed: () => _showEditMemberModal(m),
              ),
              IconButton(
                icon: Icon(Icons.lock_outline_rounded, size: 16, color: AppTheme.primaryBlue),
                tooltip: 'Change Member Password',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: () => _showChangeMemberPasswordDialog(m),
              ),
              IconButton(
                icon: _resettingPasswordMemberIds.contains(m.id)
                    ? _buttonSpinner(AppTheme.ink, size: 13, strokeWidth: 1.8)
                    : Icon(Icons.refresh_rounded, size: 16, color: AppTheme.ink),
                tooltip: 'Reset Password to SLPS2026-NEW',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: _resettingPasswordMemberIds.contains(m.id)
                    ? null
                    : () async {
                        setState(() => _resettingPasswordMemberIds.add(m.id));
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          final result = await Repository.instance
                              .adminResetMemberPassword(m.id);
                          if (!mounted) return;
                          final ok = result['success'] == true;
                          showGlassAlertWithMessenger(
                            messenger,
                            ok
                                ? 'Password reset to SLPS2026-NEW for ${m.fullName}'
                                : (result['message']?.toString() ??
                                    'Unable to reset password.'),
                            isError: !ok,
                          );
                        } finally {
                          if (mounted) {
                            setState(
                                () => _resettingPasswordMemberIds.remove(m.id));
                          }
                        }
                      },
              ),
              IconButton(
                icon: Icon(Icons.delete_outline, size: 15, color: AppTheme.danger),
                tooltip: 'Delete Record',
                constraints: AppResponsive.accessibleIconConstraints,
                padding: const EdgeInsets.all(6),
                onPressed: () => _confirmDeleteMember(m),
              ),
            ],
          ),
        ],
      ),
        ),
      ),
    );
  }

  Future<void> _showChangeMemberPasswordDialog(Member m) =>
      showAdminSetMemberPasswordDialog(context, m);

  Widget _buildInfoTag(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppTheme.muted),
        const SizedBox(width: 3),
        Text(
          text,
          style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.ink, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 3: APPROVALS & VERIFICATION QUEUE
  // ==========================================
  Widget _buildApprovalsQueueTab(List<Member> allMembers, bool isMobile) {
    final pending = allMembers.where((m) => !m.verified).toList();

    if (pending.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                  color: Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.done_all_rounded, color: AppTheme.greenDark, size: 40),
              ),
              const SizedBox(height: 14),
              Text(
                'Approvals Queue Clear',
                style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700, color: AppTheme.ink),
              ),
              const SizedBox(height: 4),
              Text(
                'All registered community members currently possess verified status.\nNew registrations will queue here for administrative approval.',
                textAlign: TextAlign.center,
                style: GoogleFonts.dmSans(fontSize: 12.5, height: 1.45, color: AppTheme.muted),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.only(
        left: AppResponsive.pagePadding(context),
        right: AppResponsive.pagePadding(context),
        top: 14,
        bottom: AppResponsive.scrollBottomPadding(context, extra: 84),
      ),
      itemCount: pending.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final m = pending[index];
        return InkWell(
          onTap: () => _showFullMemberProfileDialog(m, showApprovalActions: true),
          borderRadius: BorderRadius.circular(10),
          child: Container(
          padding: EdgeInsets.all(isMobile ? 14 : 16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.terracottaBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppTheme.terracottaLight,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'PENDING VERIFICATION',
                      style: GoogleFonts.dmSans(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.terracotta),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Tap for profile • ',
                        style: GoogleFonts.dmSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.greenDark),
                      ),
                      Text(
                        'Joined: ${m.joinedDate}',
                        style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                m.fullName,
                style: GoogleFonts.dmSans(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppTheme.ink),
              ),
              const SizedBox(height: 3),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  InkWell(
                    onTap: () => _makePhoneCall(m.phone),
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppTheme.greenLight,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.phone, size: 12, color: AppTheme.greenDark),
                          const SizedBox(width: 4),
                          Text(
                            m.phone,
                            style: GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.greenDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (m.email.isNotEmpty)
                    InkWell(
                      onTap: () => _sendEmail(m.email),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.blueLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.email_outlined, size: 12, color: AppTheme.blue),
                            const SizedBox(width: 4),
                            Text(
                              m.email,
                              style: GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.blue),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Text(
                      'Email: Not Provided',
                      style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Native Village: ${m.nativePlace} • Blood: ${m.bloodGroup} • Occupation: ${m.occupation}',
                style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted),
              ),
              Divider(color: AppTheme.line, height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.danger,
                        side: BorderSide(color: AppTheme.danger),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: _verifyingMemberIds.contains(m.id)
                          ? null
                          : () => _confirmDeleteMember(m),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Decline Record', style: GoogleFonts.dmSans(fontWeight: FontWeight.w600, fontSize: 12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.greenDark,
                        foregroundColor: AppTheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      icon: _verifyingMemberIds.contains(m.id)
                          ? _buttonSpinner(Colors.white, size: 14)
                          : const Icon(Icons.check_circle_outline, size: 16),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _verifyingMemberIds.contains(m.id) ? 'Verifying...' : 'Approve & Verify',
                          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 12),
                        ),
                      ),
                      onPressed: _verifyingMemberIds.contains(m.id)
                          ? null
                          : () async {
                              setState(() => _verifyingMemberIds.add(m.id));
                              final messenger = ScaffoldMessenger.of(context);
                              try {
                                await Repository.instance.adminToggleMemberVerification(m.id, true);
                                if (!mounted) return;
                                showGlassAlertWithMessenger(
                                  messenger,
                                  '${m.fullName} verified and approved!',
                                );
                              } finally {
                                if (mounted) {
                                  setState(() => _verifyingMemberIds.remove(m.id));
                                }
                              }
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  void _showFullMemberProfileDialog(Member m, {bool showApprovalActions = false}) {
    showAdminMemberSandboxDialog(
      context,
      member: m,
      onChanged: () {
        if (mounted) setState(() {});
      },
      onEdit: () => _showEditMemberModal(m),
      onOpenFamily: () => _showMemberFamilySheet(m),
      onDelete: () => _confirmDeleteMember(m),
    );
  }

  // ==========================================
  // TAB 4: BROADCAST NOTICES
  // ==========================================
  Widget _buildAnnouncementsTab(bool isMobile) {
    final announcements = List<AnnouncementItem>.from(
      Repository.instance.announcements,
    )..sort((a, b) {
        if (a.pinned == b.pinned) return 0;
        return a.pinned ? -1 : 1;
      });

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 20,
            vertical: 10,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Active Announcements (${announcements.length})',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.ink),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenDark,
                  foregroundColor: AppTheme.onPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                icon: const Icon(Icons.add, size: 16),
                label: Text('New Notice', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 12)),
                onPressed: _showBroadcastModal,
              ),
            ],
          ),
        ),
        Expanded(
          child: announcements.isEmpty
              ? Center(
                  child: Text('No announcements found.', style: GoogleFonts.dmSans(color: AppTheme.muted)),
                )
              : ListView.separated(
                  padding: EdgeInsets.only(
                    left: AppResponsive.pagePadding(context),
                    right: AppResponsive.pagePadding(context),
                    top: 10,
                    bottom: AppResponsive.scrollBottomPadding(context, extra: 84),
                  ),
                  itemCount: announcements.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final a = announcements[index];
                    final isUrgent = a.priority.toLowerCase() == 'urgent';
                    final isImportant = a.priority.toLowerCase() == 'important';

                    return Material(
                      color: AppTheme.surfaceWhite,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showNoticeDetailDialog(context, a),
                        child: Container(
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
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: isUrgent
                                          ? AppTheme.dangerLight
                                          : isImportant
                                              ? AppTheme.terracottaLight
                                              : AppTheme.greenLight,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      a.priority.toUpperCase(),
                                      style: GoogleFonts.dmSans(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: isUrgent
                                            ? AppTheme.danger
                                            : isImportant
                                                ? AppTheme.terracotta
                                                : AppTheme.greenDark,
                                      ),
                                    ),
                                  ),
                                  if (a.pinned) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: AppTheme.goldLight,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.push_pin, size: 9, color: AppTheme.gold),
                                          const SizedBox(width: 2),
                                          Text(
                                            'PINNED',
                                            style: GoogleFonts.dmSans(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.gold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined, size: 16, color: AppTheme.blue),
                                    tooltip: 'Edit Notice',
                                    constraints: AppResponsive.accessibleIconConstraints,
                                    padding: const EdgeInsets.all(6),
                                    onPressed: () => _showBroadcastModal(editingNotice: a),
                                  ),
                                  IconButton(
                                    icon: _deletingAnnouncementIds.contains(a.id)
                                        ? _buttonSpinner(AppTheme.danger, size: 14)
                                        : Icon(Icons.delete_outline, size: 16, color: AppTheme.danger),
                                    tooltip: 'Retire Notice',
                                    constraints: AppResponsive.accessibleIconConstraints,
                                    padding: const EdgeInsets.all(6),
                                    onPressed: _deletingAnnouncementIds.contains(a.id)
                                        ? null
                                        : () async {
                                            setState(() => _deletingAnnouncementIds.add(a.id));
                                            try {
                                              await Repository.instance.adminDeleteAnnouncement(a.id);
                                              if (mounted) {
                                                showGlassAlert(context, 'Notice deleted.');
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() => _deletingAnnouncementIds.remove(a.id));
                                              }
                                            }
                                          },
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            a.title,
                            style: GoogleFonts.dmSans(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppTheme.ink),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.description,
                            style: GoogleFonts.dmSans(fontSize: 12, height: 1.45, color: AppTheme.ink),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Published by ${a.publishedBy} • ${a.publishedDate}',
                            style: GoogleFonts.dmSans(fontSize: 10.5, color: AppTheme.muted),
                          ),
                        ],
                      ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 5: COMMUNITY ECOSYSTEM MANAGEMENT (CRUD)
  // ==========================================
  Widget _buildModulesOverviewTab(bool isMobile) {
    final allBusinesses = Repository.instance.businesses;
    final allJobs = Repository.instance.jobs;
    final allMatrimonials = Repository.instance.matrimonialProfiles;
    final q = _ecosystemSearchQuery.trim().toLowerCase();

    final businesses = q.isEmpty
        ? allBusinesses
        : allBusinesses
            .where((b) =>
                b.name.toLowerCase().contains(q) ||
                b.holderName.toLowerCase().contains(q) ||
                b.category.toLowerCase().contains(q) ||
                b.city.toLowerCase().contains(q))
            .toList();
    final jobs = q.isEmpty
        ? allJobs
        : allJobs
            .where((j) =>
                j.name.toLowerCase().contains(q) ||
                j.position.toLowerCase().contains(q) ||
                j.company.toLowerCase().contains(q) ||
                j.location.toLowerCase().contains(q))
            .toList();
    final matrimonials = q.isEmpty
        ? allMatrimonials
        : allMatrimonials
            .where((m) =>
                m.name.toLowerCase().contains(q) ||
                m.occupation.toLowerCase().contains(q) ||
                m.nativePlace.toLowerCase().contains(q) ||
                m.qualification.toLowerCase().contains(q))
            .toList();

    return Column(
      children: [
        Container(
          color: AppTheme.surfaceWhite,
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 12 : 20,
            vertical: 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'COMMUNITY ECOSYSTEM MANAGEMENT',
                        style: GoogleFonts.dmSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        'Tap any card to view details, search, edit, or add listings.',
                        style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.muted),
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.add, size: 15),
                    label: Text(
                      _ecosystemSubTab == 0
                          ? 'Add Business'
                          : (_ecosystemSubTab == 1 ? 'Add Job' : 'Add Biodata'),
                      style: GoogleFonts.dmSans(fontSize: 11.5, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      if (_ecosystemSubTab == 0) {
                        _openAdminBusinessDialog();
                      } else if (_ecosystemSubTab == 1) {
                        _openAdminJobDialog();
                      } else {
                        _openAdminMatrimonialDialog();
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) => setState(() => _ecosystemSearchQuery = v),
                style: GoogleFonts.dmSans(fontSize: 13),
                decoration: InputDecoration(
                  hintText: _ecosystemSubTab == 0
                      ? 'Search business name, owner name, or business type...'
                      : (_ecosystemSubTab == 1
                          ? 'Search job candidate, position, or company...'
                          : 'Search biodata by name, occupation, or native place...'),
                  hintStyle: GoogleFonts.dmSans(fontSize: 12, color: AppTheme.muted),
                  prefixIcon: Icon(Icons.search, size: 18, color: AppTheme.muted),
                  filled: true,
                  fillColor: AppTheme.paper,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildEcoTabChip(0, 'Businesses (${businesses.length})', Icons.store_outlined),
                    const SizedBox(width: 8),
                    _buildEcoTabChip(1, 'Job Portal (${jobs.length})', Icons.work_outline),
                    const SizedBox(width: 8),
                    _buildEcoTabChip(2, 'Matrimonial (${matrimonials.length})', Icons.favorite_border),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _ecosystemSubTab == 0
              ? _buildAdminBusinessList(businesses, isMobile)
              : (_ecosystemSubTab == 1
                  ? _buildAdminJobsList(jobs, isMobile)
                  : _buildAdminMatrimonialList(matrimonials, isMobile)),
        ),
      ],
    );
  }

  Widget _buildEcoTabChip(int index, String label, IconData icon) {
    final isSel = _ecosystemSubTab == index;
    return InkWell(
      onTap: () => setState(() => _ecosystemSubTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSel ? AppTheme.greenDark : AppTheme.paper,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSel ? AppTheme.greenDark : AppTheme.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: isSel ? Colors.white : AppTheme.ink),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSel ? Colors.white : AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminBusinessList(List<BusinessItem> list, bool isMobile) {
    if (list.isEmpty) {
      return Center(
        child: Text('No business listings recorded yet.', style: GoogleFonts.dmSans(color: AppTheme.muted)),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        12,
        AppResponsive.pagePadding(context),
        AppResponsive.scrollBottomPadding(context, extra: 84),
      ),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final b = list[index];
        return Material(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showAdminBusinessDetailSandbox(
              context,
              b,
              onEdit: () => _openAdminBusinessDialog(editing: b),
              onDelete: () async {
                setState(() => _deletingEcosystemIds.add(b.id));
                try {
                  await Repository.instance.deleteBusiness(b.id);
                  if (mounted) showGlassAlert(context, 'Business listing deleted.');
                } finally {
                  if (mounted) setState(() => _deletingEcosystemIds.remove(b.id));
                }
              },
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppTheme.greenLight, borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.storefront_outlined, color: AppTheme.greenDark, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.name, style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.ink)),
                        Text('${b.category} • Proprietor: ${b.holderName}', style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.greenDark, fontWeight: FontWeight.w600)),
                        Text('${b.address}, ${b.city} • ${b.phone}', style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 17, color: AppTheme.blue),
                    tooltip: 'Edit Business',
                    onPressed: () => _openAdminBusinessDialog(editing: b),
                  ),
                  IconButton(
                    icon: _deletingEcosystemIds.contains(b.id)
                        ? _buttonSpinner(AppTheme.danger, size: 14)
                        : Icon(Icons.delete_outline, size: 17, color: AppTheme.danger),
                    tooltip: 'Delete Business',
                    onPressed: _deletingEcosystemIds.contains(b.id)
                        ? null
                        : () async {
                            setState(() => _deletingEcosystemIds.add(b.id));
                            try {
                              await Repository.instance.deleteBusiness(b.id);
                              if (mounted) showGlassAlert(context, 'Business listing deleted.');
                            } finally {
                              if (mounted) setState(() => _deletingEcosystemIds.remove(b.id));
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAdminJobsList(List<JobProfile> list, bool isMobile) {
    if (list.isEmpty) {
      return Center(
        child: Text('No job portal profiles recorded yet.', style: GoogleFonts.dmSans(color: AppTheme.muted)),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        12,
        AppResponsive.pagePadding(context),
        AppResponsive.scrollBottomPadding(context, extra: 84),
      ),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final j = list[index];
        return Material(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showAdminJobDetailSandbox(
              context,
              j,
              onEdit: () => _openAdminJobDialog(editing: j),
              onDelete: () async {
                setState(() => _deletingEcosystemIds.add(j.id));
                try {
                  await Repository.instance.deleteJobProfile(j.id);
                  if (mounted) showGlassAlert(context, 'Job profile deleted.');
                } finally {
                  if (mounted) setState(() => _deletingEcosystemIds.remove(j.id));
                }
              },
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppTheme.blueLight, borderRadius: BorderRadius.circular(8)),
                    child: Icon(Icons.work_outline, color: AppTheme.blue, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(j.name, style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.ink)),
                        Text('${j.position} • ${j.company}', style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.greenDark, fontWeight: FontWeight.w600)),
                        Text('${j.qualification} • ${j.experience} • ${j.location} • ${j.phone}', style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 17, color: AppTheme.blue),
                    tooltip: 'Edit Job Profile',
                    onPressed: () => _openAdminJobDialog(editing: j),
                  ),
                  IconButton(
                    icon: _deletingEcosystemIds.contains(j.id)
                        ? _buttonSpinner(AppTheme.danger, size: 14)
                        : Icon(Icons.delete_outline, size: 17, color: AppTheme.danger),
                    tooltip: 'Delete Job Profile',
                    onPressed: _deletingEcosystemIds.contains(j.id)
                        ? null
                        : () async {
                            setState(() => _deletingEcosystemIds.add(j.id));
                            try {
                              await Repository.instance.deleteJobProfile(j.id);
                              if (mounted) showGlassAlert(context, 'Job profile deleted.');
                            } finally {
                              if (mounted) setState(() => _deletingEcosystemIds.remove(j.id));
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAdminMatrimonialList(List<MatrimonialProfile> list, bool isMobile) {
    if (list.isEmpty) {
      return Center(
        child: Text('No matrimonial profiles recorded yet.', style: GoogleFonts.dmSans(color: AppTheme.muted)),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        AppResponsive.pagePadding(context),
        12,
        AppResponsive.pagePadding(context),
        AppResponsive.scrollBottomPadding(context, extra: 84),
      ),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, index) {
        final m = list[index];
        return Material(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showAdminMatrimonialDetailSandbox(
              context,
              m,
              onEdit: () => _openAdminMatrimonialDialog(editing: m),
              onDelete: () async {
                setState(() => _deletingEcosystemIds.add(m.id));
                try {
                  await Repository.instance.deleteMatrimonialProfile(m.id);
                  if (mounted) showGlassAlert(context, 'Matrimonial profile deleted.');
                } finally {
                  if (mounted) setState(() => _deletingEcosystemIds.remove(m.id));
                }
              },
            ),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileAvatar(
                    photo: m.photo,
                    name: m.name,
                    radius: 20,
                    fallbackBgColor: AppTheme.terracottaLight,
                    fallbackTextColor: AppTheme.terracotta,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name, style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.ink)),
                        Text('${m.gender} • ${m.qualification} • ${m.occupation}', style: GoogleFonts.dmSans(fontSize: 11.5, color: AppTheme.greenDark, fontWeight: FontWeight.w600)),
                        Text('Native: ${m.nativePlace} • Height: ${m.height}', style: GoogleFonts.dmSans(fontSize: 11, color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.edit_outlined, size: 17, color: AppTheme.blue),
                    tooltip: 'Edit Biodata',
                    onPressed: () => _openAdminMatrimonialDialog(editing: m),
                  ),
                  IconButton(
                    icon: _deletingEcosystemIds.contains(m.id)
                        ? _buttonSpinner(AppTheme.danger, size: 14)
                        : Icon(Icons.delete_outline, size: 17, color: AppTheme.danger),
                    tooltip: 'Delete Biodata',
                    onPressed: _deletingEcosystemIds.contains(m.id)
                        ? null
                        : () async {
                            setState(() => _deletingEcosystemIds.add(m.id));
                            try {
                              await Repository.instance.deleteMatrimonialProfile(m.id);
                              if (mounted) showGlassAlert(context, 'Matrimonial profile deleted.');
                            } finally {
                              if (mounted) setState(() => _deletingEcosystemIds.remove(m.id));
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openAdminBusinessDialog({BusinessItem? editing}) {
    showAdminBusinessFormDialog(context, editing: editing);
  }

  void _openAdminJobDialog({JobProfile? editing}) {
    showAdminJobFormDialog(context, editing: editing);
  }

  void _openAdminMatrimonialDialog({MatrimonialProfile? editing}) {
    showAdminMatrimonialFormDialog(context, editing: editing);
  }

  Widget _buildTrusteesTab(bool isMobile) {
    final allTrustees = Repository.instance.trustees;
    final query = _trusteeSearchQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? allTrustees
        : allTrustees.where((t) {
            return t.name.toLowerCase().contains(query) ||
                t.designation.toLowerCase().contains(query);
          }).toList();

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.goldLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.account_balance_rounded,
                          color: AppTheme.gold,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Board of Trustees (${allTrustees.length})',
                            style: GoogleFonts.dmSans(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            'Add, edit, or remove Trustees.',
                            style: GoogleFonts.dmSans(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openTrusteeFormModal(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.greenDark,
                      foregroundColor: AppTheme.onPrimary,
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 12 : 16,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                    label: Text(
                      'Add Trustee',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search trustees by name or designation...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
                  filled: true,
                  fillColor: AppTheme.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.line),
                  ),
                ),
                style: GoogleFonts.dmSans(fontSize: 13),
                onChanged: (val) => setState(() => _trusteeSearchQuery = val),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.account_balance_outlined,
                          size: 46,
                          color: AppTheme.muted.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          query.isEmpty
                              ? 'No Trustees Added Yet'
                              : 'No Trustees Match Your Search',
                          style: GoogleFonts.dmSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          query.isEmpty
                              ? 'Tap "Add Trustee" to add a board member with their photo and designation.'
                              : 'Try clearing the search query.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.dmSans(
                            fontSize: 12.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.pagePadding(context),
                    4,
                    AppResponsive.pagePadding(context),
                    AppResponsive.scrollBottomPadding(context, extra: 84),
                  ),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final t = filtered[index];
                    final rid = t.resolvedId;
                    final isRemoving = _removingTrusteeIds.contains(rid);
                    final designation = t.designation.trim().isNotEmpty
                        ? t.designation.trim()
                        : 'Trustee';

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          TrusteePhotoAvatar(
                            photo: t.photo,
                            name: t.name,
                            width: 64,
                            height: 64,
                            borderRadius: 0,
                            fallbackBgColor: AppTheme.goldLight,
                            fallbackTextColor: AppTheme.gold,
                            circleFallback: false,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t.name,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  designation,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.greenDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit Trustee',
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 19,
                                  color: AppTheme.blue,
                                ),
                                onPressed: isRemoving
                                    ? null
                                    : () => _openTrusteeFormModal(editing: t),
                              ),
                              IconButton(
                                tooltip: 'Remove Trustee',
                                icon: isRemoving
                                    ? _buttonSpinner(AppTheme.danger, size: 16)
                                    : Icon(
                                        Icons.delete_outline,
                                        size: 19,
                                        color: AppTheme.danger,
                                      ),
                                onPressed: isRemoving
                                    ? null
                                    : () => _confirmRemoveTrustee(t),
                              ),
                            ],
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

  Future<void> _confirmRemoveTrustee(TrusteeMember trustee) async {
    final confirmed = await confirmRemoveTrusteeDialog(context, trustee);
    if (!confirmed || !mounted) return;
    final rid = trustee.resolvedId;
    setState(() => _removingTrusteeIds.add(rid));
    try {
      await Repository.instance.adminRemoveTrustee(trustee);
      if (!mounted) return;
      showGlassAlert(context, '${trustee.name} removed from Trustees.');
    } finally {
      if (mounted) {
        setState(() => _removingTrusteeIds.remove(rid));
      }
    }
  }

  Future<void> _openTrusteeFormModal({TrusteeMember? editing}) async {
    await showTrusteeFormDialog(context, editing: editing);
  }
}

typedef _ModalFieldBuilder = Widget Function(
  String label,
  TextEditingController ctrl, {
  TextInputType keyboardType,
  TextCapitalization textCapitalization,
  List<TextInputFormatter>? inputFormatters,
  FocusNode? focusNode,
  bool autofocus,
  TextInputAction? textInputAction,
  ValueChanged<String>? onSubmitted,
});

class _MemberFormModal extends StatefulWidget {
  final Member? member;
  final _ModalFieldBuilder buildField;
  final void Function({required bool isEdit}) onSaved;

  const _MemberFormModal({
    required this.member,
    required this.buildField,
    required this.onSaved,
  });

  @override
  State<_MemberFormModal> createState() => _MemberFormModalState();
}

class _MemberFormModalState extends State<_MemberFormModal> {
  static const _allowedBloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  ];
  static const _allowedMemberTypes = [
    'Active Life Member',
    'Patron Member',
    'Honorary Trustee',
    'Associate Member',
  ];

  late final TextEditingController _fNameCtrl;
  late final TextEditingController _mNameCtrl;
  late final TextEditingController _lNameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _nativeCtrl;
  late final TextEditingController _occCtrl;
  late final TextEditingController _qualCtrl;
  final FocusNode _fNameFocusNode = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();

  late String _roleVal;
  late String _bloodVal;
  late String _memberTypeVal;
  bool _isSubmitting = false;
  String? _modalError;
  String? _glassToastText;
  bool _showGlassToast = false;
  Timer? _glassToastTimer;

  bool get _isEditing => widget.member != null;

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    _fNameCtrl = TextEditingController(text: m?.firstName ?? '');
    _mNameCtrl = TextEditingController(text: m?.middleName ?? '');
    _lNameCtrl = TextEditingController(text: m?.lastName ?? '');
    _phoneCtrl = TextEditingController(text: m?.phone ?? '');
    _emailCtrl = TextEditingController(text: m?.email ?? '');
    _nativeCtrl = TextEditingController(text: m?.nativePlace ?? '');
    _occCtrl = TextEditingController(text: m?.occupation ?? '');
    _qualCtrl = TextEditingController(text: m?.qualification ?? '');
    _roleVal = Member.normalizeRole(m?.role, membershipType: m?.membershipType);
    _bloodVal = _allowedBloodGroups.contains(m?.bloodGroup) ? m!.bloodGroup : 'B+';
    _memberTypeVal = _allowedMemberTypes.contains(m?.membershipType)
        ? m!.membershipType
        : 'Active Life Member';
  }

  @override
  void dispose() {
    _glassToastTimer?.cancel();
    _fNameFocusNode.dispose();
    _scrollCtrl.dispose();
    _fNameCtrl.dispose();
    _mNameCtrl.dispose();
    _lNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _nativeCtrl.dispose();
    _occCtrl.dispose();
    _qualCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_isSubmitting) return;
    if (_fNameCtrl.text.trim().isEmpty || _lNameCtrl.text.trim().isEmpty) {
      setState(() {
        _modalError = 'First Name and Last Name are required.';
      });
      if (_fNameCtrl.text.trim().isEmpty && !_isEditing) {
        _fNameFocusNode.requestFocus();
      }
      return;
    }

    setState(() {
      _isSubmitting = true;
      _modalError = null;
    });

    try {
      if (_isEditing) {
        final updated = widget.member!.copyWith(
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          role: _roleVal,
          bloodGroup: _bloodVal,
          membershipType: _memberTypeVal,
        );
        final res = await Repository.instance.adminUpdateMember(updated);
        if (res['success'] != true) {
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _modalError = res['message']?.toString() ?? 'Unable to update member.';
            });
          }
          return;
        }
        if (mounted) {
          Navigator.of(context).pop();
        }
        widget.onSaved(isEdit: true);
      } else {
        final newId = Repository.instance.generateNextMemberId();
        final newM = Member(
          id: newId,
          firstName: _fNameCtrl.text.trim(),
          middleName: _mNameCtrl.text.trim(),
          lastName: _lNameCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          dateOfBirth: '2000-01-01',
          gender: 'Male',
          bloodGroup: _bloodVal,
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          nativePlace: _nativeCtrl.text.trim(),
          membershipType: _memberTypeVal,
          role: _roleVal,
          verified: true,
        );
        final res = await Repository.instance.adminAddMember(newM);
        if (res['success'] != true) {
          if (mounted) {
            setState(() {
              _isSubmitting = false;
              _modalError = res['message']?.toString() ?? 'Unable to add member.';
            });
          }
          return;
        }
        widget.onSaved(isEdit: false);
        if (!mounted) return;

        _fNameCtrl.clear();
        _mNameCtrl.clear();
        _lNameCtrl.clear();
        _phoneCtrl.clear();
        _emailCtrl.clear();
        _nativeCtrl.clear();
        _occCtrl.clear();
        _qualCtrl.clear();
        _glassToastTimer?.cancel();
        setState(() {
          _roleVal = 'Member';
          _bloodVal = 'B+';
          _memberTypeVal = 'Active Life Member';
          _glassToastText = 'Added ${newM.fullName}';
          _showGlassToast = true;
          _isSubmitting = false;
        });
        _glassToastTimer = Timer(const Duration(milliseconds: 2400), () {
          if (mounted) {
            setState(() => _showGlassToast = false);
          }
        });
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.jumpTo(0);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _fNameFocusNode.requestFocus();
          }
        });
      }
    } finally {
      if (mounted && _isSubmitting) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmallScreen = screenWidth < 500;
    final submitAction = _isEditing ? null : TextInputAction.done;
    final void Function(String)? onFieldSubmitted =
        _isEditing ? null : (_) => _submitForm();

    final modalContent = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Container(
            height: AppResponsive.bottomSheetHeight(context, fraction: 0.90),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 20,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            padding: EdgeInsets.only(
              top: 16,
              left: isSmallScreen ? 16 : 22,
              right: isSmallScreen ? 16 : 22,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: AppTheme.greenLight,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            _isEditing ? 'UPDATE RECORD' : 'NEW REGISTRATION',
                            style: GoogleFonts.dmSans(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.greenDark,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isEditing
                              ? 'Edit Community Member'
                              : 'Register New Member',
                          style: GoogleFonts.dmSans(
                            fontSize: isSmallScreen ? 17 : 19,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isEditing
                              ? 'Editing: ${widget.member!.fullName} (${widget.member!.id})'
                              : 'Enter verified personal details to add to directory',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: AppTheme.muted,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppTheme.muted, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Divider(color: AppTheme.line, height: 20),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isSmallScreen) ...[
                        widget.buildField(
                          'First Name *',
                          _fNameCtrl,
                          textCapitalization: TextCapitalization.words,
                          inputFormatters: const [
                            FirstLetterUpperCaseFormatter(),
                          ],
                          focusNode: _isEditing ? null : _fNameFocusNode,
                          autofocus: !_isEditing,
                          textInputAction: submitAction,
                          onSubmitted: onFieldSubmitted,
                        ),
                        const SizedBox(height: 12),
                        widget.buildField('Middle / Father Name', _mNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter(),
                            ],
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                        const SizedBox(height: 12),
                        widget.buildField('Last Name / Surname *', _lNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            inputFormatters: const [
                              FirstLetterUpperCaseFormatter(),
                            ],
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                        const SizedBox(height: 12),
                        widget.buildField('Phone Number', _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: widget.buildField(
                                'First Name *',
                                _fNameCtrl,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: const [
                                  FirstLetterUpperCaseFormatter(),
                                ],
                                focusNode: _isEditing ? null : _fNameFocusNode,
                                autofocus: !_isEditing,
                                textInputAction: submitAction,
                                onSubmitted: onFieldSubmitted,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: widget.buildField('Middle Name', _mNameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  inputFormatters: const [
                                    FirstLetterUpperCaseFormatter(),
                                  ],
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: widget.buildField(
                                  'Last Name / Surname *', _lNameCtrl,
                                  textCapitalization: TextCapitalization.words,
                                  inputFormatters: const [
                                    FirstLetterUpperCaseFormatter(),
                                  ],
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: widget.buildField('Phone Number', _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (isSmallScreen) ...[
                        widget.buildField('Email Address', _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                        const SizedBox(height: 12),
                        widget.buildField(
                            'Native Place (Village, Saurashtra)', _nativeCtrl,
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: widget.buildField(
                                  'Email Address', _emailCtrl,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: widget.buildField(
                                  'Native Place (Village)', _nativeCtrl,
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (isSmallScreen) ...[
                        widget.buildField('Occupation', _occCtrl,
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                        const SizedBox(height: 12),
                        widget.buildField('Qualification', _qualCtrl,
                            textInputAction: submitAction,
                            onSubmitted: onFieldSubmitted),
                      ] else ...[
                        Row(
                          children: [
                            Expanded(
                              child: widget.buildField('Occupation', _occCtrl,
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: widget.buildField(
                                  'Qualification', _qualCtrl,
                                  textInputAction: submitAction,
                                  onSubmitted: onFieldSubmitted),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      ResponsiveFormPair(
                        spacing: 12,
                        first: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MEMBER ROLE',
                              style: GoogleFonts.dmSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceAlt,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: Builder(
                                builder: (context) {
                                  final isChief =
                                      Repository.instance.isChiefAdmin;
                                  final isTargetAdmin = _isEditing &&
                                      (widget.member!.isAdminRole ||
                                          widget.member!.isChiefAdminMember);
                                  final isRoleLocked =
                                      !isChief && isTargetAdmin;
                                  final allowedRoles =
                                      Repository.instance.assignableRoles;
                                  final roleOptions = isRoleLocked
                                      ? <String>[_roleVal]
                                      : (allowedRoles.contains(_roleVal)
                                          ? allowedRoles
                                          : <String>[
                                              _roleVal,
                                              ...allowedRoles,
                                            ]);

                                  return DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _roleVal,
                                      isExpanded: true,
                                      items: roleOptions
                                          .map((r) => DropdownMenuItem(
                                                value: r,
                                                child: Text(
                                                  r,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: GoogleFonts.dmSans(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: isRoleLocked
                                          ? null
                                          : (val) {
                                              if (val != null) {
                                                setState(
                                                    () => _roleVal = val);
                                              }
                                            },
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        second: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BLOOD GROUP',
                              style: GoogleFonts.dmSans(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: AppTheme.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceAlt,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.line),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _bloodVal,
                                  isExpanded: true,
                                  items: _allowedBloodGroups
                                      .map((b) => DropdownMenuItem(
                                            value: b,
                                            child: Text(
                                              b,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.dmSans(
                                                  fontSize: 13,
                                                  fontWeight:
                                                      FontWeight.w600),
                                            ),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _bloodVal = val);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'MEMBERSHIP TIER',
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceAlt,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.line),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _memberTypeVal,
                                isExpanded: true,
                                items: _allowedMemberTypes
                                    .map((t) => DropdownMenuItem(
                                          value: t,
                                          child: Text(
                                            t,
                                            style: GoogleFonts.dmSans(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600),
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _memberTypeVal = val);
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              if (_modalError != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerLight,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppTheme.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _modalError!,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.greenDark,
                  foregroundColor: AppTheme.onPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        _isEditing
                            ? 'Save Changes'
                            : 'Confirm & Register Member',
                        style: GoogleFonts.dmSans(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
    );

    if (_isEditing) return modalContent;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () => _submitForm(),
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
            _submitForm(),
      },
      child: Focus(
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            modalContent,
            if (_glassToastText != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                child: IgnorePointer(
                  child: Center(
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      offset:
                          _showGlassToast ? Offset.zero : const Offset(0, 0.25),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: _showGlassToast ? 1.0 : 0.0,
                        child: GlassToastPill(message: _glassToastText!),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showAdminMemberFamilySheet(
  BuildContext context, {
  required Member member,
  VoidCallback? onChanged,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AdminMemberFamilySheet(
      member: member,
      onChanged: onChanged ?? () {},
    ),
  );
}

class _AdminMemberFamilySheet extends StatefulWidget {
  final Member member;
  final VoidCallback onChanged;

  const _AdminMemberFamilySheet({
    required this.member,
    required this.onChanged,
  });

  @override
  State<_AdminMemberFamilySheet> createState() =>
      _AdminMemberFamilySheetState();
}

class _AdminMemberFamilySheetState extends State<_AdminMemberFamilySheet> {
  static const List<String> _relationOptions = [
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
  static const List<String> _genderOptions = ['Male', 'Female', 'Other'];
  static const List<String> _bloodOptions = [
    'A+',
    'A-',
    'B+',
    'B-',
    'AB+',
    'AB-',
    'O+',
    'O-',
  ];
  static const List<String> _maritalOptions = [
    'Single',
    'Married',
    'Divorced',
    'Widowed',
  ];
  static const List<String> _roleOptions = [
    'Family Member',
    'Committee Member',
  ];

  final _nameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _occCtrl = TextEditingController();
  final _qualCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _maternalCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  String _selectedRelation = 'Spouse';
  String _selectedGender = 'Female';
  String? _selectedBlood;
  String? _selectedMarital;
  String _selectedRole = 'Family Member';

  bool _isSyncing = false;
  bool _isSaving = false;
  bool _showForm = false;
  FamilyMember? _editingFamily;
  final Set<String> _deletingIds = {};
  final Set<String> _roleUpdatingIds = {};
  String? _formError;
  String? _glassToastText;
  bool _showGlassToast = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _showForm = Repository.instance
        .familyMembersStrictlyForHead(widget.member.id)
        .isEmpty;
    _syncFamily();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _occCtrl.dispose();
    _qualCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _maternalCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _syncFamily() async {
    setState(() => _isSyncing = true);
    await Repository.instance.syncFamilyMembersFromSheets(
      headMemberId: widget.member.id,
    );
    if (!mounted) return;
    setState(() {
      _isSyncing = false;
      if (_editingFamily == null &&
          Repository.instance
              .familyMembersStrictlyForHead(widget.member.id)
              .isEmpty) {
        _showForm = true;
      }
    });
    widget.onChanged();
  }

  void _showToast(String msg) {
    _toastTimer?.cancel();
    setState(() {
      _glassToastText = msg;
      _showGlassToast = true;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) setState(() => _showGlassToast = false);
    });
  }

  void _resetForm() {
    _editingFamily = null;
    _nameCtrl.clear();
    _dobCtrl.clear();
    _occCtrl.clear();
    _qualCtrl.clear();
    _phoneCtrl.clear();
    _emailCtrl.clear();
    _maternalCtrl.clear();
    _selectedRelation = 'Spouse';
    _selectedGender = widget.member.gender == 'Male' ? 'Female' : 'Male';
    _selectedBlood = null;
    _selectedMarital = null;
    _selectedRole = 'Family Member';
    _formError = null;
  }

  void _startEdit(FamilyMember f) {
    setState(() {
      _editingFamily = f;
      _showForm = true;
      _formError = null;
      _nameCtrl.text = f.name;
      _dobCtrl.text = formatDisplayDob(f.dob);
      _occCtrl.text = f.occupation;
      _qualCtrl.text = f.qualification;
      _phoneCtrl.text = f.phone;
      _emailCtrl.text = f.email;
      _maternalCtrl.text = f.maternalSurname;
      _selectedRelation =
          _relationOptions.contains(f.relation) ? f.relation : 'Other';
      _selectedGender = _genderOptions.contains(f.gender) ? f.gender : 'Male';
      _selectedBlood = _bloodOptions.contains(f.bloodGroup) ? f.bloodGroup : null;
      _selectedMarital =
          _maritalOptions.contains(f.maritalStatus) ? f.maritalStatus : null;
      _selectedRole = FamilyMember.normalizeRole(f.role);
    });
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickDob() async {
    final picked = await showDobCalendarPicker(context, _dobCtrl);
    if (picked && mounted) setState(() {});
  }

  Future<void> _saveFamilyMember() async {
    if (_isSaving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _formError = 'Please enter family member full name.');
      return;
    }

    String normalizedDob = '';
    if (_dobCtrl.text.trim().isNotEmpty) {
      final parsed = parseFlexibleDate(_dobCtrl.text.trim());
      if (parsed == null) {
        setState(
          () => _formError =
              'Please enter a valid Date of Birth (DD-MM-YYYY or YYYY-MM-DD).',
        );
        return;
      }
      normalizedDob = formatIsoDate(parsed);
    }

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    try {
      if (_editingFamily != null) {
        final updated = _editingFamily!.copyWith(
          name: name,
          relation: _selectedRelation,
          dob: normalizedDob,
          gender: _selectedGender,
          maritalStatus: _selectedMarital ?? '',
          bloodGroup: _selectedBlood ?? '',
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          maternalSurname: _maternalCtrl.text.trim(),
          headMemberId: widget.member.id,
          headMemberName: widget.member.fullName,
          nativePlace: widget.member.nativePlace,
          role: _selectedRole,
        );
        await Repository.instance.updateFamilyMember(updated);
        if (!mounted) return;
        setState(() {
          _resetForm();
          _showForm = false;
        });
        _showToast('Updated $name');
      } else {
        final newFm = FamilyMember(
          id: 'SLPS-FAM-${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          relation: _selectedRelation,
          dob: normalizedDob,
          gender: _selectedGender,
          maritalStatus: _selectedMarital ?? '',
          bloodGroup: _selectedBlood ?? '',
          occupation: _occCtrl.text.trim(),
          qualification: _qualCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          maternalSurname: _maternalCtrl.text.trim(),
          headMemberId: widget.member.id,
          headMemberName: widget.member.fullName,
          nativePlace: widget.member.nativePlace,
          role: _selectedRole,
        );
        await Repository.instance.addFamilyMember(newFm);
        if (!mounted) return;
        setState(() {
          _resetForm();
          _showForm = false;
        });
        _showToast('Added $name to family');
      }
      widget.onChanged();
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _deleteFamily(FamilyMember f) async {
    if (_deletingIds.contains(f.id)) return;
    setState(() => _deletingIds.add(f.id));
    try {
      await Repository.instance.deleteFamilyMember(f.id);
      if (!mounted) return;
      if (_editingFamily?.id == f.id) {
        _resetForm();
      }
      setState(() {});
      _showToast('Removed ${f.name}');
      widget.onChanged();
    } finally {
      if (mounted) setState(() => _deletingIds.remove(f.id));
    }
  }

  InputDecoration _fieldDecoration(String label, {String? hint, Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: AppTheme.surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: AppTheme.greenDark, width: 1.5),
      ),
      suffixIcon: suffixIcon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final familyList =
        Repository.instance.familyMembersStrictlyForHead(widget.member.id);

    final sheetContent = SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Container(
            height: AppResponsive.bottomSheetHeight(context, fraction: 0.90),
            decoration: BoxDecoration(
              color: AppTheme.surfaceWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: EdgeInsets.only(
              top: 14,
              left: 18,
              right: 18,
              bottom: MediaQuery.of(context).viewInsets.bottom + 18,
            ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.terracottaLight,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'FAMILY DATABASE',
                                style: GoogleFonts.dmSans(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppTheme.terracotta,
                                ),
                              ),
                            ),
                            if (_isSyncing) ...[
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: AppTheme.greenDark,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${widget.member.fullName} (${widget.member.id})',
                          style: GoogleFonts.dmSans(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Synced with cloud database across all member devices',
                          style: GoogleFonts.dmSans(
                            fontSize: 11.5,
                            color: AppTheme.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: AppTheme.muted, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Divider(color: AppTheme.line, height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Family Members (${familyList.length})',
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          _showForm ? AppTheme.surfaceAlt : AppTheme.greenDark,
                      foregroundColor:
                          _showForm ? AppTheme.ink : Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: Icon(
                      _showForm ? Icons.close : Icons.person_add_alt_1_rounded,
                      size: 15,
                    ),
                    label: Text(
                      _showForm ? 'Close Form' : 'Add Family Member',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        if (_showForm) {
                          _resetForm();
                          _showForm = false;
                        } else {
                          _resetForm();
                          _showForm = true;
                        }
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_showForm) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.paper,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _editingFamily != null
                                    ? 'Edit Family Member'
                                    : 'New Family Member',
                                style: GoogleFonts.dmSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                inputFormatters: const [
                                  FirstLetterUpperCaseFormatter(),
                                ],
                                decoration: _fieldDecoration('Full Name *'),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: _selectedRelation,
                                isExpanded: true,
                                decoration:
                                    _fieldDecoration('Relationship to Member *'),
                                items: _relationOptions
                                    .map((r) => DropdownMenuItem(
                                          value: r,
                                          child: Text(r),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() {
                                      _selectedRelation = val;
                                      if ([
                                        'Mother',
                                        'Sister',
                                        'Daughter',
                                        'Grandmother',
                                        'Mother-in-law',
                                        'Aunt',
                                        'Niece',
                                      ].contains(val)) {
                                        _selectedGender = 'Female';
                                      } else if ([
                                        'Father',
                                        'Brother',
                                        'Son',
                                        'Grandfather',
                                        'Father-in-law',
                                        'Uncle',
                                        'Nephew',
                                      ].contains(val)) {
                                        _selectedGender = 'Male';
                                      }
                                    });
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _dobCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: const [DobInputFormatter()],
                                decoration: _fieldDecoration(
                                  'Date of Birth',
                                  hint: 'DD-MM-YYYY',
                                  suffixIcon: IconButton(
                                    icon: const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 17,
                                    ),
                                    onPressed: _pickDob,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ResponsiveFormPair(
                                spacing: 8,
                                first: DropdownButtonFormField<String>(
                                  value: _selectedGender,
                                  isExpanded: true,
                                  decoration: _fieldDecoration('Gender'),
                                  items: _genderOptions
                                      .map((g) => DropdownMenuItem(
                                            value: g,
                                            child: Text(g),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _selectedGender = val);
                                    }
                                  },
                                ),
                                second: DropdownButtonFormField<String>(
                                  value: _selectedBlood,
                                  isExpanded: true,
                                  hint: Text(
                                    'Select',
                                    style: GoogleFonts.dmSans(
                                      fontSize: 12.5,
                                      color: AppTheme.muted,
                                    ),
                                  ),
                                  decoration:
                                      _fieldDecoration('Blood Group'),
                                  items: _bloodOptions
                                      .map((b) => DropdownMenuItem(
                                            value: b,
                                            child: Text(b),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    setState(() => _selectedBlood = val);
                                  },
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: _selectedMarital,
                                isExpanded: true,
                                hint: Text(
                                  'Select Marital Status',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12.5,
                                    color: AppTheme.muted,
                                  ),
                                ),
                                decoration: _fieldDecoration('Marital Status'),
                                items: _maritalOptions
                                    .map((m) => DropdownMenuItem(
                                          value: m,
                                          child: Text(m),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  setState(() => _selectedMarital = val);
                                },
                              ),
                              const SizedBox(height: 10),
                              ResponsiveFormPair(
                                spacing: 8,
                                first: TextField(
                                  controller: _occCtrl,
                                  decoration:
                                      _fieldDecoration('Occupation'),
                                ),
                                second: TextField(
                                  controller: _qualCtrl,
                                  decoration:
                                      _fieldDecoration('Qualification'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ResponsiveFormPair(
                                spacing: 8,
                                first: TextField(
                                  controller: _phoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  decoration:
                                      _fieldDecoration('Phone Number'),
                                ),
                                second: TextField(
                                  controller: _maternalCtrl,
                                  decoration:
                                      _fieldDecoration('Maternal Surname'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                value: _selectedRole,
                                isExpanded: true,
                                decoration: _fieldDecoration('Role (Scanner Access)'),
                                items: _roleOptions
                                    .map((r) => DropdownMenuItem(
                                          value: r,
                                          child: Text(
                                            r == 'Committee Member'
                                                ? 'Committee Member (Can Scan QR)'
                                                : 'Family Member (Default)',
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedRole = val);
                                  }
                                },
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _emailCtrl,
                                keyboardType: TextInputType.emailAddress,
                                decoration: _fieldDecoration('Email Address'),
                              ),
                              if (_formError != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  _formError!,
                                  style: GoogleFonts.dmSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.danger,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.greenDark,
                                  foregroundColor: AppTheme.onPrimary,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                ),
                                onPressed:
                                    _isSaving ? null : _saveFamilyMember,
                                child: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        _editingFamily != null
                                            ? 'Save Family Member'
                                            : 'Confirm & Save Family Member',
                                        style: GoogleFonts.dmSans(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (familyList.isEmpty && !_showForm)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Text(
                            'No family members added for ${widget.member.fullName} yet.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.dmSans(
                              fontSize: 12.5,
                              color: AppTheme.muted,
                            ),
                          ),
                        )
                      else
                        ...familyList.map(
                          (f) => Material(
                            color: AppTheme.paper,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => ProfileQrPassDialog.showForFamilyMember(
                                context,
                                familyMember: f,
                                familyHead: widget.member,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppTheme.line),
                                ),
                                child: Row(
                                  children: [
                                    ProfileAvatar(
                                      photo: f.photo,
                                      name: f.name,
                                      radius: 18,
                                      fallbackBgColor: AppTheme.terracottaLight,
                                      fallbackTextColor: AppTheme.terracotta,
                                      showEditBadge: true,
                                      onTap: () async {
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
                                        await Repository.instance
                                            .updateFamilyMember(
                                          f.copyWith(photo: nextPhoto),
                                        );
                                        if (!mounted) return;
                                        _showToast(
                                          nextPhoto.isEmpty
                                              ? '${f.name} photo removed'
                                              : '${f.name} photo updated!',
                                        );
                                        widget.onChanged();
                                      },
                                    ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f.name,
                                        style: GoogleFonts.dmSans(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.ink,
                                        ),
                                      ),
                                      Text(
                                        [
                                          f.relation,
                                          if (f.bloodGroup.isNotEmpty)
                                            'Blood: ${f.bloodGroup}',
                                          f.gender,
                                          if (f.dob.isNotEmpty)
                                            'DOB: ${formatDisplayDob(f.dob)}',
                                        ].join(' • '),
                                        style: GoogleFonts.dmSans(
                                          fontSize: 11,
                                          color: AppTheme.muted,
                                        ),
                                      ),
                                      if (f.occupation.isNotEmpty ||
                                          f.phone.isNotEmpty)
                                        Text(
                                          [
                                            if (f.occupation.isNotEmpty)
                                              f.occupation,
                                            if (f.phone.isNotEmpty) f.phone,
                                          ].join(' • '),
                                          style: GoogleFonts.dmSans(
                                            fontSize: 10.5,
                                            color: AppTheme.ink,
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: f.isCommitteeRole
                                              ? const Color(0xFFDBEAFE)
                                              : AppTheme.surfaceWhite,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: f.isCommitteeRole
                                                ? const Color(0xFF3B82F6)
                                                : AppTheme.line,
                                          ),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<String>(
                                            value: FamilyMember.normalizeRole(f.role),
                                            isDense: true,
                                            icon: _roleUpdatingIds.contains(f.id)
                                                ? const SizedBox(
                                                    width: 12,
                                                    height: 12,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 1.8,
                                                    ),
                                                  )
                                                : Icon(
                                                    Icons.arrow_drop_down,
                                                    size: 16,
                                                    color: f.isCommitteeRole
                                                        ? const Color(0xFF1E3A8A)
                                                        : AppTheme.muted,
                                                  ),
                                            style: GoogleFonts.dmSans(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: f.isCommitteeRole
                                                  ? const Color(0xFF1E3A8A)
                                                  : AppTheme.ink,
                                            ),
                                            items: _roleOptions
                                                .map((r) => DropdownMenuItem(
                                                      value: r,
                                                      child: Text(r),
                                                    ))
                                                .toList(),
                                            onChanged: _roleUpdatingIds.contains(f.id)
                                                ? null
                                                : (newRole) async {
                                                    if (newRole == null ||
                                                        newRole ==
                                                            FamilyMember.normalizeRole(
                                                                f.role)) {
                                                      return;
                                                    }
                                                    setState(() =>
                                                        _roleUpdatingIds.add(f.id));
                                                    try {
                                                      final ok = await Repository
                                                          .instance
                                                          .adminUpdateFamilyMemberRole(
                                                        f,
                                                        newRole,
                                                      );
                                                      if (!mounted) return;
                                                      if (ok) {
                                                        _showToast(
                                                            '${f.name} role set to $newRole');
                                                        widget.onChanged();
                                                      }
                                                    } finally {
                                                      if (mounted) {
                                                        setState(() =>
                                                            _roleUpdatingIds
                                                                .remove(f.id));
                                                      }
                                                    }
                                                  },
                                          ),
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
                                  tooltip: 'View Family QR Pass',
                                  onPressed: () =>
                                      ProfileQrPassDialog.showForFamilyMember(
                                    context,
                                    familyMember: f,
                                    familyHead: widget.member,
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                    color: AppTheme.blue,
                                  ),
                                  tooltip: 'Edit Family Member',
                                  onPressed: () => _startEdit(f),
                                ),
                                IconButton(
                                  icon: _deletingIds.contains(f.id)
                                      ? SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.danger,
                                          ),
                                        )
                                      : Icon(
                                          Icons.delete_outline,
                                          size: 17,
                                          color: AppTheme.danger,
                                        ),
                                  tooltip: 'Delete Family Member',
                                  onPressed: _deletingIds.contains(f.id)
                                      ? null
                                      : () => _deleteFamily(f),
                                ),
                              ],
                            ),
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
    ),
    );

    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        sheetContent,
        if (_glassToastText != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            child: IgnorePointer(
              child: Center(
                child: AnimatedSlide(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  offset: _showGlassToast ? Offset.zero : const Offset(0, 0.25),
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: _showGlassToast ? 1.0 : 0.0,
                    child: GlassToastPill(message: _glassToastText!),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}