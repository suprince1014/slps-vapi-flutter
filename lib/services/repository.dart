import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/member.dart';
import '../models/dashboard_models.dart';
import '../models/audit_log.dart';
import '../widgets/processing_overlay.dart';
import 'fcm_service.dart';
import 'sheet_api_service.dart';

String _encodeJsonSync(Object value) => jsonEncode(value);

Future<String> _encodeJsonAsync(List<Map<String, dynamic>> items) {
  if (items.length < 40) return Future.value(jsonEncode(items));
  return compute(_encodeJsonSync, items);
}

class LiveUserRefreshResult {
  final bool changed;
  final bool roleChanged;
  final bool verificationChanged;
  final String? previousRole;
  final String? newRole;
  final bool? verified;

  const LiveUserRefreshResult({
    this.changed = false,
    this.roleChanged = false,
    this.verificationChanged = false,
    this.previousRole,
    this.newRole,
    this.verified,
  });
}

class DecodedQrIdentity {
  final bool isFamilyMember;
  final Member? member;
  final FamilyMember? familyMember;
  final Member? headMember;

  const DecodedQrIdentity._({
    required this.isFamilyMember,
    this.member,
    this.familyMember,
    this.headMember,
  });

  factory DecodedQrIdentity.member(Member member) => DecodedQrIdentity._(
        isFamilyMember: false,
        member: member,
      );

  factory DecodedQrIdentity.family(
    FamilyMember familyMember, {
    Member? headMember,
  }) =>
      DecodedQrIdentity._(
        isFamilyMember: true,
        familyMember: familyMember,
        headMember: headMember,
      );

  String get id => isFamilyMember ? familyMember!.id : member!.id;
  String get fullName => isFamilyMember ? familyMember!.name : member!.fullName;
  String get bloodGroup =>
      isFamilyMember ? familyMember!.bloodGroup : member!.bloodGroup;
  String get phone => isFamilyMember
      ? (familyMember!.phone.isNotEmpty
          ? familyMember!.phone
          : (headMember?.phone ?? ''))
      : member!.phone;
  String get nativePlace => isFamilyMember
      ? (familyMember!.nativePlace.isNotEmpty
          ? familyMember!.nativePlace
          : (headMember?.nativePlace ?? ''))
      : member!.nativePlace;
  String get headName => isFamilyMember
      ? (familyMember!.headMemberName.isNotEmpty
          ? familyMember!.headMemberName
          : (headMember?.fullName ?? ''))
      : '';
  String get headId => isFamilyMember
      ? (familyMember!.headMemberId.isNotEmpty
          ? familyMember!.headMemberId
          : (headMember?.id ?? ''))
      : '';
}

class Repository extends ChangeNotifier {
  static final Repository instance = Repository._internal();
  Repository._internal();

  List<CommitteeMember>? _cachedCommittee;
  List<TrusteeMember>? _cachedTrustees;
  Map<String, int>? _cachedFamilyCountByHead;

  void _invalidateDerivedCaches() {
    _cachedCommittee = null;
    _cachedTrustees = null;
    _cachedFamilyCountByHead = null;
  }

  @override
  void notifyListeners() {
    _invalidateDerivedCaches();
    super.notifyListeners();
  }

  static const String _sessionUserKey = 'slps_current_user_session';
  static const String _sessionFamilyKey = 'slps_current_family_session_v1';
  static const String _adminSessionKey = 'slps_chief_admin_session';

  /// Monotonic counter bumped on every login/logout so in-flight background
  /// syncs never resurrect a cleared session after sign-out.
  int _sessionEpoch = 0;
  static const String _membersListKey = 'slps_members_cache';
  static const String _hasSyncedSheetsKey = 'slps_has_synced_sheets';
  static const String _familyKey = 'slps_family_members';
  static const String _businessesKey = 'slps_businesses';
  static const String _jobsKey = 'slps_jobs';
  static const String _matrimonialKey = 'slps_matrimonial';
  static const String _announcementsKey = 'slps_announcements';
  static const String _trusteesKey = 'slps_trustees_v2';
  static const String _committeeDesignationsKey = 'slps_committee_designations_v1';
  static const String _removedTrusteesKey = 'slps_removed_trustees_v2';
  static const String _eventsKey = 'slps_community_events';
  static const String _readNotificationsKey = 'slps_read_notification_ids';
  static const String _chiefAdminUserKey = 'slps_chief_admin_username';
  static const String _chiefAdminPassKey = 'slps_chief_admin_password';
  static const String _auditLogsKey = 'slps_audit_logs_v1';
  static const String _adsKey = 'slps_ads_v1';

  // Demo Member Data matching web credentials
  static final Member demoMember = Member(
    id: 'SLPS-2026-1001',
    firstName: 'Suprince',
    middleName: 'Vijaybhai',
    lastName: 'Kakadiya',
    phone: '+91 94081 91506',
    email: 'kakadiyasuprince@gmail.com',
    dateOfBirth: '2006-01-11',
    gender: 'Male',
    maritalStatus: 'Single',
    bloodGroup: 'B+',
    occupation: 'Software Engineer & Volunteer',
    qualification: 'B.Tech in Computer Science',
    nativePlace: 'Roghel, Saurashtra',
    membershipType: 'Active Life Member',
    role: 'Admin',
    joinedDate: '14 Jan 2024',
    verified: true,
    permanentAddress: Address(
      house: '401, Yashvi Nestoya',
      street: 'Chharwada Road',
      city: 'Vapi',
      district: 'Valsad',
      state: 'Gujarat',
      pincode: '396191',
    ),
    nativeAddress: Address(
      house: 'Sardar Chowk',
      street: 'Main Bazar Road',
      city: 'Roghel',
      district: 'Amreli',
      state: 'Gujarat',
      pincode: '365601',
    ),
  );

  Member? _currentUser;
  Member? get currentUser => _currentUser;
  FamilyMember? _currentFamilyMember;
  FamilyMember? get currentFamilyMember => _currentFamilyMember;
  bool get isFamilyMemberSession => _currentFamilyMember != null;
  String get effectiveMemberId =>
      _currentFamilyMember?.id ?? _currentUser?.id ?? '';
  String get effectiveHeadMemberId =>
      _currentFamilyMember?.headMemberId.isNotEmpty == true
          ? _currentFamilyMember!.headMemberId
          : (_currentUser?.id ?? '');
  bool get isLoggedIn => _currentUser != null;

  // Admin Session State & Master Credentials
  bool _isAdminSession = false;
  bool get isAdminSession => _isAdminSession;

  static const String adminMasterUsername = '6356555500';
  static const String adminMasterPassword = 'adminslps@2268';

  String _chiefAdminUsername = adminMasterUsername;
  String _chiefAdminPassword = adminMasterPassword;

  String get chiefAdminUsername => _chiefAdminUsername;
  bool get isChiefAdminUsernameNumeric =>
      RegExp(r'^\d{10}$').hasMatch(_chiefAdminUsername);

  bool matchesChiefAdminUsername(String input) {
    final raw = input.trim();
    if (raw.isEmpty) return false;
    if (raw.toLowerCase() == _chiefAdminUsername.toLowerCase()) return true;
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    final confDigits = _chiefAdminUsername.replaceAll(RegExp(r'\D'), '');
    if (confDigits.length == 10 && _chiefAdminUsername == confDigits) {
      return digits == confDigits ||
          digits == '91$confDigits' ||
          digits == '0$confDigits';
    }
    return false;
  }

  static bool isChiefAdminPhone(String input) {
    return Repository.instance.matchesChiefAdminUsername(input);
  }

  bool get isUserAdmin {
    if (_isAdminSession) return true;
    if (isFamilyMemberSession) return false;
    return _currentUser?.isAdminRole ?? false;
  }

  /// True only for Chief Admin (SLPS) authenticated via Chief Admin credentials.
  bool get isChiefAdmin => _isAdminSession;

  String get activeActorId {
    if (_isAdminSession) return 'SLPS-ADMIN-01';
    if (_currentFamilyMember != null) return _currentFamilyMember!.id;
    return _currentUser?.id ?? 'Admin';
  }

  String get activeActorLabel {
    if (_isAdminSession) return 'Chief Admin (SLPS-ADMIN-01)';
    final fam = _currentFamilyMember;
    if (fam != null) {
      final headId = fam.headMemberId.isNotEmpty
          ? fam.headMemberId
          : (_currentUser?.id ?? '');
      return '${fam.name} (${fam.id} • Head: $headId)';
    }
    final user = _currentUser;
    if (user != null) {
      final name = user.fullName.trim();
      return name.isNotEmpty ? '$name (${user.id})' : user.id;
    }
    return 'System';
  }

  /// Roles assignable by the currently active administrator.
  List<String> get assignableRoles {
    if (isChiefAdmin) {
      return const ['Member', 'Committee Member', 'Trustee', 'Admin'];
    }
    if (isUserAdmin) {
      return const ['Member', 'Committee Member', 'Trustee'];
    }
    return const ['Member'];
  }

  /// Enforces `updates.md`: only Chief Admin (SLPS) can assign/modify Admin roles.
  bool canAssignRole(String targetRole, {Member? targetMember}) {
    final canonicalTarget = Member.normalizeRole(targetRole);
    if (isChiefAdmin) return true;
    if (isFamilyMemberSession) return false;
    if (_currentUser != null && !isUserAdmin) return false;
    if (canonicalTarget == 'Admin') return false;
    if (targetMember != null &&
        (targetMember.isAdminRole || targetMember.isChiefAdminMember)) {
      return false;
    }
    return true;
  }

  bool get isUserCommittee {
    if (isFamilyMemberSession) {
      return _currentFamilyMember?.isCommitteeRole ?? false;
    }
    return _currentUser?.isCommitteeRole ?? false;
  }

  bool get isUserCommitteeOrAdmin {
    return isUserAdmin || isUserCommittee;
  }

  bool get isUserTrustee =>
      !isFamilyMemberSession && (_currentUser?.isTrusteeRole ?? false);

  bool authenticateAdmin(String username, String password) {
    final trimmedUser = username.trim();
    final trimmedPass = password.trim();
    if (matchesChiefAdminUsername(trimmedUser) &&
        trimmedPass == _chiefAdminPassword) {
      _isAdminSession = true;
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setBool(_adminSessionKey, true))
          .catchError((_) => false);
      recordAuditLog(
        action: 'CHIEF_ADMIN_LOGIN',
        actor: 'Chief Admin (SLPS-ADMIN-01)',
        details: 'Chief Admin signed in (username: $trimmedUser)',
        category: 'auth',
        suspicious: false,
      );
      notifyListeners();
      return true;
    }
    recordAuditLog(
      action: 'CHIEF_ADMIN_LOGIN_FAILED',
      actor: trimmedUser.isNotEmpty ? trimmedUser : 'Unknown',
      details: 'Failed Chief Admin login attempt with username "$trimmedUser"',
      category: 'security',
      suspicious: true,
    );
    return false;
  }

  Future<bool> authenticateChiefAdminWithRemote(
    String username,
    String password,
  ) async {
    final trimmedUser = username.trim();
    final trimmedPass = password.trim();
    if (matchesChiefAdminUsername(trimmedUser) &&
        trimmedPass == _chiefAdminPassword) {
      _isAdminSession = true;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_adminSessionKey, true);
      await recordAuditLog(
        action: 'CHIEF_ADMIN_LOGIN',
        actor: 'Chief Admin (SLPS-ADMIN-01)',
        details: 'Chief Admin signed in (username: $trimmedUser)',
        category: 'auth',
        suspicious: false,
        backendAlreadyLogs: true,
      );
      unawaited(
        SheetApiService.instance
            .verifyChiefAdminLogin(username: trimmedUser, password: trimmedPass)
            .catchError((_) => <String, dynamic>{}),
      );
      notifyListeners();
      return true;
    }

    // Fallback check against backend in case Chief Admin changed credentials on another device
    try {
      final resp = await SheetApiService.instance.verifyChiefAdminLogin(
        username: trimmedUser,
        password: trimmedPass,
      );
      final remoteUser = (resp['username'] ?? '').toString().trim();
      if (resp['status'] == 'success' && remoteUser.isNotEmpty) {
        final verifiedUsername = remoteUser;
        _chiefAdminUsername = verifiedUsername;
        _chiefAdminPassword = trimmedPass;
        _isAdminSession = true;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_chiefAdminUserKey, _chiefAdminUsername);
        await prefs.setString(_chiefAdminPassKey, _chiefAdminPassword);
        await prefs.setBool(_adminSessionKey, true);
        await recordAuditLog(
          action: 'CHIEF_ADMIN_LOGIN',
          actor: 'Chief Admin (SLPS-ADMIN-01)',
          details: 'Chief Admin signed in (username: $verifiedUsername)',
          category: 'auth',
          suspicious: false,
          backendAlreadyLogs: true,
        );
        notifyListeners();
        return true;
      }
    } catch (_) {}

    await recordAuditLog(
      action: 'CHIEF_ADMIN_LOGIN_FAILED',
      actor: trimmedUser.isNotEmpty ? trimmedUser : 'Unknown',
      details: 'Failed Chief Admin login attempt with username "$trimmedUser"',
      category: 'security',
      suspicious: true,
      backendAlreadyLogs: true,
    );
    return false;
  }

  Future<Map<String, dynamic>> updateChiefAdminCredentials({
    required String currentPassword,
    required String newUsername,
    String newPassword = '',
  }) async {
    if (!isChiefAdmin) {
      await recordAuditLog(
        action: 'UNAUTHORIZED_ACTION',
        actor: activeActorLabel,
        details: 'Unauthorized attempt to modify Chief Admin credentials',
        category: 'security',
        suspicious: true,
      );
      return {
        'success': false,
        'message': 'Only Chief Admin (SLPS) can change these credentials.',
      };
    }

    final cleanCurrent = currentPassword.trim();
    final cleanUser = newUsername.trim();
    final cleanNewPass = newPassword.trim();

    if (cleanCurrent != _chiefAdminPassword) {
      await recordAuditLog(
        action: 'CHIEF_ADMIN_CREDS_FAILED',
        actor: 'Chief Admin (SLPS-ADMIN-01)',
        details:
            'Failed Chief Admin credential update (incorrect current password)',
        category: 'security',
        suspicious: true,
      );
      return {
        'success': false,
        'message': 'Current password is incorrect.',
      };
    }

    if (cleanUser.length < 3 || RegExp(r'\s').hasMatch(cleanUser)) {
      return {
        'success': false,
        'message': 'Username must be at least 3 characters without spaces.',
      };
    }

    if (cleanNewPass.isNotEmpty && cleanNewPass.length < 6) {
      return {
        'success': false,
        'message': 'New password must be at least 6 characters long.',
      };
    }

    bool syncedRemote = false;
    try {
      final resp = await SheetApiService.instance.updateChiefAdminCredentials(
        adminId: activeActorId,
        currentPassword: cleanCurrent,
        newUsername: cleanUser,
        newPassword: cleanNewPass,
      );
      if (resp['status'] == 'error') {
        final code = (resp['code'] ?? '').toString();
        if (code == 'INVALID_CURRENT_PASSWORD' || code == 'CHIEF_ADMIN_ONLY') {
          return {
            'success': false,
            'message':
                resp['message']?.toString() ?? 'Could not update credentials.',
          };
        }
      } else if (resp['status'] == 'success') {
        syncedRemote = true;
      }
    } catch (_) {}

    final prevUser = _chiefAdminUsername;
    _chiefAdminUsername = cleanUser;
    if (cleanNewPass.isNotEmpty) {
      _chiefAdminPassword = cleanNewPass;
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chiefAdminUserKey, _chiefAdminUsername);
    await prefs.setString(_chiefAdminPassKey, _chiefAdminPassword);

    final parts = <String>[];
    if (cleanUser != prevUser) {
      parts.add('username ($prevUser -> $cleanUser)');
    }
    if (cleanNewPass.isNotEmpty) {
      parts.add('password');
    }
    if (parts.isEmpty) {
      parts.add('credentials');
    }

    await recordAuditLog(
      action: 'CHIEF_ADMIN_CREDS_UPDATED',
      actor: 'Chief Admin (SLPS-ADMIN-01)',
      details: 'Updated Chief Admin ${parts.join(" and ")}',
      category: 'settings',
      suspicious: false,
      backendAlreadyLogs: syncedRemote,
    );
    notifyListeners();
    return {
      'success': true,
      'username': _chiefAdminUsername,
      'message': 'Chief Admin credentials updated successfully.',
    };
  }

  Future<void> logoutAdmin() async {
    _sessionEpoch++;
    if (_isAdminSession) {
      unawaited(
        recordAuditLog(
          action: 'LOGOUT',
          actor: 'Chief Admin (SLPS-ADMIN-01)',
          details: 'Chief Admin exited Admin Portal',
          category: 'auth',
          suspicious: false,
        ),
      );
    }
    _isAdminSession = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_adminSessionKey);
    } catch (_) {}
    notifyListeners();
  }

  List<Member> _allMembers = [];
  List<Member> get allMembers => _allMembers;

  List<FamilyMember> _familyMembers = [];
  List<FamilyMember> get familyMembers => _familyMembers;

  List<FamilyMember> familyMembersForHead(String headMemberId) {
    if (headMemberId.trim().isEmpty) return _familyMembers;
    final target = headMemberId.trim().toLowerCase();
    return _familyMembers
        .where(
          (f) =>
              f.headMemberId.isEmpty ||
              f.headMemberId.trim().toLowerCase() == target,
        )
        .toList();
  }

  List<FamilyMember> familyMembersStrictlyForHead(String headMemberId) {
    final target = headMemberId.trim().toLowerCase();
    if (target.isEmpty) return const [];
    return _familyMembers
        .where((f) => f.headMemberId.trim().toLowerCase() == target)
        .toList();
  }

  /// O(1) cached count of family members strictly under [headMemberId].
  int familyCountForHead(String headMemberId) {
    final target = headMemberId.trim().toLowerCase();
    if (target.isEmpty) return 0;
    var counts = _cachedFamilyCountByHead;
    if (counts == null) {
      counts = <String, int>{};
      for (final f in _familyMembers) {
        final key = f.headMemberId.trim().toLowerCase();
        if (key.isEmpty) continue;
        counts[key] = (counts[key] ?? 0) + 1;
      }
      _cachedFamilyCountByHead = counts;
    }
    return counts[target] ?? 0;
  }

  List<BusinessItem> _businesses = [];
  List<BusinessItem> get businesses => _businesses;

  List<JobProfile> _jobs = [];
  List<JobProfile> get jobs => _jobs;

  List<MatrimonialProfile> _matrimonialProfiles = [];
  List<MatrimonialProfile> get matrimonialProfiles => _matrimonialProfiles;

  List<CommitteeMember> _committee = [];
  Map<String, String> _committeeDesignations = {};

  String _committeeDesignationKeyFor(String memberId, String name) {
    final idKey = memberId.trim().toLowerCase();
    if (idKey.isNotEmpty) return idKey;
    return _normalizePersonKey(name);
  }

  List<CommitteeMember> get committee {
    final cached = _cachedCommittee;
    if (cached != null) return cached;
    final result = _committee
        .where(
          (c) =>
              !c.isTrustee &&
              !c.role.trim().toLowerCase().contains('trustee'),
        )
        .map((c) {
          final key = _committeeDesignationKeyFor(c.memberId, c.name);
          final customDesig = _committeeDesignations[key]?.trim() ?? '';
          if (customDesig.isEmpty) return c;
          return CommitteeMember(
            memberId: c.memberId,
            name: c.name,
            designation: customDesig,
            occupation: c.occupation,
            tenure: c.tenure,
            committee: c.committee,
            role: c.role,
            isTrustee: c.isTrustee,
            phone: c.phone,
            email: c.email,
            address: c.address,
            bio: c.bio,
          );
        })
        .toList();
    final seenIds = <String>{
      for (final c in result)
        if (c.memberId.isNotEmpty) c.memberId.trim().toLowerCase(),
    };
    final seenNames = <String>{
      for (final c in result) _normalizePersonKey(c.name),
    };

    final dynamicMembers = _allMembers
        .where((m) => m.isCommitteeRole && !m.isTrusteeRole)
        .toList()
      ..sort((a, b) =>
          a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));

    for (final m in dynamicMembers) {
      final idKey = m.id.trim().toLowerCase();
      final nameKey = _normalizePersonKey(m.fullName);
      if ((idKey.isNotEmpty && seenIds.contains(idKey)) ||
          (nameKey.isNotEmpty && seenNames.contains(nameKey))) {
        continue;
      }
      if (idKey.isNotEmpty) seenIds.add(idKey);
      if (nameKey.isNotEmpty) seenNames.add(nameKey);

      final desigKey = _committeeDesignationKeyFor(m.id, m.fullName);
      final customDesig = _committeeDesignations[desigKey]?.trim() ?? '';

      result.add(
        CommitteeMember(
          memberId: m.id,
          name: m.fullName,
          designation: customDesig.isNotEmpty ? customDesig : 'Committee Member',
          occupation: m.occupation,
          committee: 'Managing Committee',
          role: 'Committee Member',
          isTrustee: false,
          phone: m.phone,
          email: m.email,
          address: _formatMemberLocation(m),
          bio: _buildMemberBio(m),
        ),
      );
    }

    _cachedCommittee = result;
    return result;
  }

  List<TrusteeMember> _trustees = [];
  Set<String> _removedTrusteeIds = {};

  List<TrusteeMember> _defaultSeededTrustees() => const <TrusteeMember>[];

  Future<bool> _writeStringIfChanged(
    SharedPreferences prefs,
    String key,
    String nextJson,
  ) async {
    if (prefs.getString(key) == nextJson) return false;
    await prefs.setString(key, nextJson);
    return true;
  }

  Future<bool> _saveTrusteesToPrefs([SharedPreferences? existingPrefs]) async {
    final prefs = existingPrefs ?? await SharedPreferences.getInstance();
    final nextTrusteesJson = jsonEncode(_trustees.map((t) => t.toJson()).toList());
    final changedTrustees = await _writeStringIfChanged(
      prefs,
      _trusteesKey,
      nextTrusteesJson,
    );
    final nextRemoved = _removedTrusteeIds.toList();
    final prevRemoved = prefs.getStringList(_removedTrusteesKey) ?? const <String>[];
    final changedRemoved = prevRemoved.length != nextRemoved.length ||
        !prevRemoved.toSet().containsAll(nextRemoved);
    if (changedRemoved) {
      await prefs.setStringList(_removedTrusteesKey, nextRemoved);
    }
    return changedTrustees || changedRemoved;
  }

  List<TrusteeMember> get trustees {
    final cached = _cachedTrustees;
    if (cached != null) return cached;

    final byMemberId = <String, TrusteeMember>{};
    for (final t in _trustees) {
      final mid = t.memberId.trim().toLowerCase();
      if (mid.isNotEmpty) byMemberId[mid] = t;
    }

    final dynamicTrustees =
        _allMembers.where((m) => m.isTrusteeRole).toList()
          ..sort((a, b) =>
              a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));

    final result = <TrusteeMember>[];
    for (final m in dynamicTrustees) {
      final existing = byMemberId[m.id.trim().toLowerCase()];
      final desig = (existing != null && existing.designation.trim().isNotEmpty)
          ? existing.designation.trim()
          : 'Trustee';
      final year = _extractYear(m.joinedDate);
      result.add(
        TrusteeMember(
          id: existing?.id ?? 'TR-${m.id}',
          memberId: m.id,
          name: m.fullName,
          designation: desig,
          appointed: year.isNotEmpty ? year : '2026',
          photo: m.avatar,
          phone: m.phone,
          email: m.email,
          address: _formatMemberLocation(m),
          bio: _buildMemberBio(m),
        ),
      );
    }

    _cachedTrustees = result;
    return result;
  }

  static String _normalizePersonKey(String name) {
    return name
        .replaceAll(RegExp(r'^(shri|smt\.?)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  static String _phoneLast10(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return '';
    return digits.substring(digits.length - 10);
  }

  static String _extractYear(String value) {
    final match = RegExp(r'\b(19|20)\d{2}\b').firstMatch(value);
    return match?.group(0) ?? '';
  }

  static String _formatMemberLocation(Member m) {
    final parts = <String>[];
    if (m.permanentAddress.city.trim().isNotEmpty) {
      parts.add(m.permanentAddress.city.trim());
    }
    if (m.nativePlace.trim().isNotEmpty &&
        !parts.any((p) => p.toLowerCase() == m.nativePlace.trim().toLowerCase())) {
      parts.add('Native: ${m.nativePlace.trim()}');
    }
    return parts.isNotEmpty ? parts.join(' • ') : 'Vapi';
  }

  static String _buildMemberBio(Member m) {
    final parts = <String>[];
    if (m.occupation.trim().isNotEmpty) {
      parts.add(m.occupation.trim());
    }
    if (m.qualification.trim().isNotEmpty) {
      parts.add(m.qualification.trim());
    }
    if (m.nativePlace.trim().isNotEmpty) {
      parts.add('Native: ${m.nativePlace.trim()}');
    }
    return parts.join(' • ');
  }

  List<AnnouncementItem> _announcements = [];
  List<AnnouncementItem> get announcements => _announcements;

  List<EventItem> _events = [];
  List<EventItem> get events => _events;
  List<EventItem> get communityEvents => _events;

  List<NotificationItem> _notifications = [];
  List<NotificationItem> get notifications => _notifications;

  final List<AdItem> _ads = [
    const AdItem(
      id: 'AD-01',
      title: 'Gujarat Samaj Heritage',
      mediaType: AdMediaType.image,
      mediaUrl: 'assets/images/ads/ad_1.webp',
    ),
    const AdItem(
      id: 'AD-02',
      title: 'Ayodhya Dham Mandir',
      mediaType: AdMediaType.image,
      mediaUrl: 'assets/images/ads/ad_2.webp',
    ),
    const AdItem(
      id: 'AD-03',
      title: 'Gujarat Budget 2024',
      mediaType: AdMediaType.image,
      mediaUrl: 'assets/images/ads/ad_3.webp',
    ),
    const AdItem(
      id: 'AD-04',
      title: 'Shri Ram Janmabhoomi Mandir',
      mediaType: AdMediaType.image,
      mediaUrl: 'assets/images/ads/ad_4.webp',
    ),
    const AdItem(
      id: 'AD-05',
      title: 'Ram Lalla Darshan',
      mediaType: AdMediaType.image,
      mediaUrl: 'assets/images/ads/ad_5.webp',
    ),
  ];

  List<AdItem> get ads => List.unmodifiable(_ads);
  List<AdItem> get activeAds =>
      _ads.where((ad) => ad.isActive).toList(growable: false);

  final List<SocialPost> _socialPosts = [];
  String _socialFbPageUrl = '';
  String _socialIgHandle = 'slpsvapi.2007';

  List<SocialPost> get socialPosts => List.unmodifiable(_socialPosts);
  String get socialFbPageUrl => _socialFbPageUrl;
  String get socialIgHandle => _socialIgHandle;

  final List<AttendedEventItem> _myAttendedEvents = [];
  List<AttendedEventItem> get myAttendedEvents =>
      List.unmodifiable(_myAttendedEvents);

  Future<bool> syncMyAttendedEvents({bool notify = true}) async {
    final targetId = _currentFamilyMember?.id ?? _currentUser?.id ?? '';
    if (targetId.trim().isEmpty || _isAdminSession) {
      _myAttendedEvents.clear();
      if (notify) notifyListeners();
      return true;
    }
    try {
      final raw = await SheetApiService.instance.getMyAttendedEvents(targetId);
      if (raw == null) return false;
      final parsed = raw
          .whereType<Map>()
          .map((e) => AttendedEventItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.eventId.isNotEmpty)
          .toList();
      _myAttendedEvents
        ..clear()
        ..addAll(parsed);
      if (notify) notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> syncSocialFeedFromBackend({bool notify = true}) async {
    try {
      final res = await SheetApiService.instance.getSocialFeed();
      if (res == null) return false;
      final rawList = res['data'];
      if (rawList is List) {
        final parsed = rawList
            .whereType<Map>()
            .map((e) => SocialPost.fromJson(Map<String, dynamic>.from(e)))
            .where((p) => p.id.isNotEmpty)
            .toList();
        _socialPosts
          ..clear()
          ..addAll(parsed);
      }
      _socialFbPageUrl = (res['fb_page_url'] ?? '').toString();
      final ig = (res['ig_handle'] ?? '').toString().trim();
      if (ig.isNotEmpty) _socialIgHandle = ig;
      if (notify) notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void setAds(List<AdItem> items) {
    _ads
      ..clear()
      ..addAll(items);
    notifyListeners();
    _saveAdsToPrefs();
  }

  Future<Map<String, dynamic>> addAd(AdItem ad) async {
    if (!isUserAdmin) {
      return {
        'success': false,
        'message': 'Only Admin or Chief Admin can post advertisements.',
      };
    }
    _ads.insert(0, ad);
    notifyListeners();
    await _saveAdsToPrefs();
    try {
      final res = await SheetApiService.instance.upsertAd(
        id: ad.id,
        title: ad.title,
        subtitle: ad.subtitle,
        sponsorName: ad.sponsorName,
        mediaType: ad.mediaType.name,
        mediaUrl: ad.mediaUrl,
        actionUrl: ad.actionUrl,
        instagramUrl: ad.instagramUrl,
        facebookUrl: ad.facebookUrl,
        ctaLabel: ad.ctaLabel,
        isActive: ad.isActive,
        durationSeconds: ad.durationSeconds,
        adminId: activeActorId,
      );
      if (res['status'] == 'success') {
        return {'success': true};
      }
      return {
        'success': false,
        'message': res['message']?.toString() ?? 'Failed to sync advertisement.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Network error syncing advertisement.'};
    }
  }

  Future<Map<String, dynamic>> updateAd(AdItem updated) async {
    if (!isUserAdmin) {
      return {
        'success': false,
        'message': 'Only Admin or Chief Admin can customize advertisements.',
      };
    }
    final idx = _ads.indexWhere((a) => a.id == updated.id);
    if (idx >= 0) {
      _ads[idx] = updated;
      notifyListeners();
      await _saveAdsToPrefs();
    }
    try {
      final res = await SheetApiService.instance.upsertAd(
        id: updated.id,
        title: updated.title,
        subtitle: updated.subtitle,
        sponsorName: updated.sponsorName,
        mediaType: updated.mediaType.name,
        mediaUrl: updated.mediaUrl,
        actionUrl: updated.actionUrl,
        instagramUrl: updated.instagramUrl,
        facebookUrl: updated.facebookUrl,
        ctaLabel: updated.ctaLabel,
        isActive: updated.isActive,
        durationSeconds: updated.durationSeconds,
        adminId: activeActorId,
      );
      if (res['status'] == 'success') {
        return {'success': true};
      }
      return {
        'success': false,
        'message': res['message']?.toString() ?? 'Failed to update advertisement.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Network error updating advertisement.'};
    }
  }

  Future<Map<String, dynamic>> removeAd(String id) async {
    if (!isUserAdmin) {
      return {
        'success': false,
        'message': 'Only Admin or Chief Admin can delete advertisements.',
      };
    }
    final removedIndex = _ads.indexWhere((a) => a.id == id);
    final removedItem = removedIndex >= 0 ? _ads[removedIndex] : null;
    _ads.removeWhere((a) => a.id == id);
    notifyListeners();
    await _saveAdsToPrefs();
    try {
      final res = await SheetApiService.instance.deleteAd(
        id: id,
        adminId: activeActorId,
      );
      if (res['status'] == 'success') {
        return {'success': true};
      }
      // If server explicitly rejected (e.g. unauthorized), restore locally
      final msg = res['message']?.toString() ?? '';
      if (removedItem != null && !msg.toLowerCase().contains('network error')) {
        _ads.insert(removedIndex.clamp(0, _ads.length), removedItem);
        notifyListeners();
        await _saveAdsToPrefs();
      }
      return {
        'success': false,
        'message': msg.isNotEmpty ? msg : 'Failed to delete advertisement.',
      };
    } catch (e) {
      return {'success': false, 'message': 'Network error deleting advertisement.'};
    }
  }

  Future<bool> syncAdsFromBackend({bool notify = true}) async {
    try {
      final remoteAds = await SheetApiService.instance.getAds();
      if (remoteAds == null) return false;
      final parsed = remoteAds
          .whereType<Map>()
          .map((e) => AdItem.fromJson(Map<String, dynamic>.from(e)))
          .where((a) => a.id.isNotEmpty && a.mediaUrl.isNotEmpty)
          .toList();
      _ads
        ..clear()
        ..addAll(parsed);
      await _saveAdsToPrefs();
      if (notify) notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveAdsToPrefs([SharedPreferences? existingPrefs]) async {
    final prefs = existingPrefs ?? await SharedPreferences.getInstance();
    await _writeStringIfChanged(
      prefs,
      _adsKey,
      jsonEncode(_ads.map((e) => e.toJson()).toList()),
    );
  }

  List<AuditLogEntry> _auditLogs = [];
  List<AuditLogEntry> get auditLogs => List.unmodifiable(_auditLogs);
  int get suspiciousLogCount =>
      _auditLogs.where((log) => log.suspicious).length;

  int get unreadNotificationCount =>
      _notifications.where((n) => n.unread).length;

  Future<bool> _saveAuditLogsToPrefs([SharedPreferences? existingPrefs]) async {
    final prefs = existingPrefs ?? await SharedPreferences.getInstance();
    final encoded = await _encodeJsonAsync(
      _auditLogs.map((e) => e.toJson()).toList(),
    );
    return _writeStringIfChanged(prefs, _auditLogsKey, encoded);
  }

  Future<void> recordAuditLog({
    required String action,
    String? actor,
    required String details,
    String? category,
    bool? suspicious,
    bool backendAlreadyLogs = false,
  }) async {
    final now = DateTime.now();
    final id = 'LOG-${now.microsecondsSinceEpoch}-${_auditLogs.length}';
    final resolvedActor =
        (actor != null && actor.trim().isNotEmpty) ? actor.trim() : activeActorLabel;
    final resolvedCategory =
        (category != null && category.trim().isNotEmpty)
            ? category.trim().toLowerCase()
            : AuditLogEntry.inferCategory(action);
    final resolvedSuspicious =
        suspicious ?? AuditLogEntry.inferSuspicious(action, details);
    final entry = AuditLogEntry(
      id: id,
      action: action.trim().toUpperCase(),
      actor: resolvedActor,
      details: details.trim(),
      timestamp: AuditLogEntry.formatTimestamp(now),
      isoTimestamp: now.toUtc().toIso8601String(),
      category: resolvedCategory,
      suspicious: resolvedSuspicious,
      synced: backendAlreadyLogs,
    );

    _auditLogs.insert(0, entry);
    try {
      await _saveAuditLogsToPrefs();
    } catch (_) {}
    notifyListeners();

    if (!backendAlreadyLogs) {
      unawaited(
        SheetApiService.instance
            .appendAuditLog(
              logId: entry.id,
              logAction: entry.action,
              performedBy: entry.actor,
              details: entry.details,
              category: entry.category,
              suspicious: entry.suspicious,
              timestamp: entry.timestamp,
              isoTimestamp: entry.isoTimestamp,
            )
            .then((res) async {
          if (res['status'] == 'success') {
            final idx = _auditLogs.indexWhere((e) => e.id == entry.id);
            if (idx != -1) {
              _auditLogs[idx] = _auditLogs[idx].copyWith(synced: true);
              await _saveAuditLogsToPrefs();
            }
          }
        }).catchError((_) {}),
      );
    }
  }

  Future<bool> syncAuditLogsFromSheets({bool notify = true}) async {
    if (!isChiefAdmin) return false;
    try {
      // Flush any unsynced local entries first
      final pending = _auditLogs.where((e) => !e.synced).toList();
      for (final item in pending) {
        try {
          final res = await SheetApiService.instance.appendAuditLog(
            logId: item.id,
            logAction: item.action,
            performedBy: item.actor,
            details: item.details,
            category: item.category,
            suspicious: item.suspicious,
            timestamp: item.timestamp,
            isoTimestamp: item.isoTimestamp,
          );
          if (res['status'] == 'success') {
            final idx = _auditLogs.indexWhere((e) => e.id == item.id);
            if (idx != -1) {
              _auditLogs[idx] = _auditLogs[idx].copyWith(synced: true);
            }
          }
        } catch (_) {}
      }

      final remoteList = await SheetApiService.instance.getAuditLogs(
        adminId: activeActorId,
      );
      if (remoteList == null) return false;

      final mergedById = <String, AuditLogEntry>{};
      final remoteEntries = <AuditLogEntry>[];
      for (final raw in remoteList.whereType<Map>()) {
        final parsed = AuditLogEntry.fromJson(Map<String, dynamic>.from(raw));
        if (parsed.id.isEmpty && parsed.action.isEmpty) continue;
        final key = parsed.id.isNotEmpty
            ? parsed.id
            : '${parsed.action}_${parsed.actor}_${parsed.timestamp}';
        mergedById[key] = parsed.copyWith(id: key, synced: true);
        remoteEntries.add(mergedById[key]!);
      }

      // Keep local logs that don't have a matching remote duplicate
      for (final local in _auditLogs) {
        if (mergedById.containsKey(local.id)) continue;
        final hasMirror = remoteEntries.any(
          (r) =>
              r.action == local.action &&
              r.sortDate.difference(local.sortDate).inSeconds.abs() <= 30 &&
              (r.details == local.details ||
                  r.actor == local.actor ||
                  local.synced),
        );
        if (!hasMirror) {
          mergedById[local.id] = local;
        }
      }

      final merged = mergedById.values.toList()
        ..sort((a, b) => b.sortDate.compareTo(a.sortDate));
      _auditLogs = merged;
      final changed = await _saveAuditLogsToPrefs();
      if (changed && notify) {
        notifyListeners();
      }
      return changed;
    } catch (_) {}
    return false;
  }

  Future<void> initialize() async {
    _invalidateDerivedCaches();
    _lastFullSyncAt = null;
    final prefs = await SharedPreferences.getInstance();
    _isAdminSession = prefs.getBool(_adminSessionKey) ?? false;
    _chiefAdminUsername =
        prefs.getString(_chiefAdminUserKey) ?? adminMasterUsername;
    _chiefAdminPassword =
        prefs.getString(_chiefAdminPassKey) ?? adminMasterPassword;
    _inFlightFullSync = null;

    // 0. Audit Logs (24x7 Lifetime Local Cache)
    final cachedLogs = prefs.getString(_auditLogsKey);
    if (cachedLogs != null) {
      try {
        final List decoded = jsonDecode(cachedLogs);
        _auditLogs = decoded
            .whereType<Map>()
            .map((e) => AuditLogEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
          ..sort((a, b) => b.sortDate.compareTo(a.sortDate));
      } catch (_) {
        _auditLogs = [];
      }
    } else {
      _auditLogs = [];
    }

    // 0b. Advertisements (Local Cache)
    final cachedAds = prefs.getString(_adsKey);
    if (cachedAds != null && cachedAds.trim().isNotEmpty) {
      try {
        final List decoded = jsonDecode(cachedAds);
        final parsed = decoded
            .whereType<Map>()
            .map((e) => AdItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _ads
          ..clear()
          ..addAll(parsed);
      } catch (_) {
        // Keep default ads on parse error
      }
    }

    // 1. Session check
    final savedUser = prefs.getString(_sessionUserKey);
    if (savedUser != null) {
      try {
        _currentUser = Member.fromJson(jsonDecode(savedUser));
      } catch (e) {
        _currentUser = null;
      }
    } else {
      _currentUser = null;
    }

    final savedFamily = prefs.getString(_sessionFamilyKey);
    if (savedFamily != null && _currentUser != null) {
      try {
        _currentFamilyMember = FamilyMember.fromJson(jsonDecode(savedFamily));
      } catch (_) {
        _currentFamilyMember = null;
      }
    } else {
      _currentFamilyMember = null;
    }

    // 2. Members List
    final hasSyncedSheets = prefs.getBool(_hasSyncedSheetsKey) ?? false;
    final cachedMembers = prefs.getString(_membersListKey);
    if (cachedMembers != null) {
      try {
        final List decoded = jsonDecode(cachedMembers);
        _allMembers = decoded.map((e) => Member.fromJson(e)).toList();
      } catch (_) {
        _allMembers = [];
      }
    } else {
      _allMembers = [];
    }

    if (_allMembers.isEmpty || (!hasSyncedSheets && _allMembers.length < 300)) {
      try {
        final jsonString =
            await rootBundle.loadString('assets/data/members.json');
        final List decoded = jsonDecode(jsonString);
        if (decoded.length > _allMembers.length) {
          _allMembers = decoded.map((e) => Member.fromJson(e)).toList();
          await prefs.setString(_membersListKey, jsonString);
        }
      } catch (e) {
        if (_allMembers.isEmpty) _allMembers = [demoMember];
      }
    }

    // Two-way background sync with Google Sheets on launch
    syncWithGoogleSheets().then((_) {}).catchError((_) {});

    // 3. Family Members
    final cachedFamily = prefs.getString(_familyKey);
    if (cachedFamily != null) {
      try {
        final List decoded = jsonDecode(cachedFamily);
        _familyMembers = decoded.map((e) => FamilyMember.fromJson(e)).toList();
      } catch (_) {
        _familyMembers = [];
      }
    } else {
      _familyMembers = [];
    }

    // 4. Businesses
    final cachedBiz = prefs.getString(_businessesKey);
    if (cachedBiz != null) {
      try {
        final List decoded = jsonDecode(cachedBiz);
        _businesses = decoded.map((e) => BusinessItem.fromJson(e)).toList();
      } catch (_) {
        _businesses = [];
      }
    } else {
      _businesses = [];
    }

    // 5. Job Profiles
    final cachedJobs = prefs.getString(_jobsKey);
    if (cachedJobs != null) {
      try {
        final List decoded = jsonDecode(cachedJobs);
        _jobs = decoded.map((e) => JobProfile.fromJson(e)).toList();
      } catch (_) {
        _jobs = [];
      }
    } else {
      _jobs = [];
    }

    // 6. Matrimonial Profiles
    final cachedMat = prefs.getString(_matrimonialKey);
    if (cachedMat != null) {
      try {
        final List decoded = jsonDecode(cachedMat);
        _matrimonialProfiles =
            decoded.map((e) => MatrimonialProfile.fromJson(e)).toList();
      } catch (_) {
        _matrimonialProfiles = [];
      }
    } else {
      _matrimonialProfiles = [];
    }

    // 7. Managing Committee
    _committee = [];
    _committeeDesignations = {};
    final cachedCommitteeDesig = prefs.getString(_committeeDesignationsKey);
    if (cachedCommitteeDesig != null) {
      try {
        final Map decoded = jsonDecode(cachedCommitteeDesig);
        _committeeDesignations = decoded.map(
          (k, v) => MapEntry(k.toString(), v.toString()),
        );
      } catch (_) {
        _committeeDesignations = {};
      }
    }

    // 8. Board of Trustees
    final removedList = prefs.getStringList(_removedTrusteesKey) ?? const <String>[];
    _removedTrusteeIds = removedList.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();

    final cachedTrustees = prefs.getString(_trusteesKey);
    if (cachedTrustees != null) {
      try {
        final List decoded = jsonDecode(cachedTrustees);
        _trustees = decoded
            .whereType<Map>()
            .map((e) => TrusteeMember.fromJson(Map<String, dynamic>.from(e)))
            .where((t) => t.name.isNotEmpty && !_removedTrusteeIds.contains(t.resolvedId))
            .toList();
      } catch (_) {
        _trustees = _defaultSeededTrustees();
      }
    } else {
      _trustees = _defaultSeededTrustees();
    }

    // 9. Announcements
    final cachedAnn = prefs.getString(_announcementsKey);
    if (cachedAnn != null) {
      try {
        final List decoded = jsonDecode(cachedAnn);
        _announcements = decoded
            .whereType<Map>()
            .map((e) => AnnouncementItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }
    if (_announcements.isEmpty) {
      _announcements = [
      AnnouncementItem(
        id: 'ANN-01',
        title: 'Mega Blood Donation & Free Medical Health Screening Camp',
        priority: 'Normal',
        pinned: true,
        publishedBy: 'Medical Aid Committee',
        publishedDate: '11 Nov 2026',
        description:
            'Annual voluntary blood donation drive and comprehensive medical health screening organized at Samaj Bhavan in association with Haria L.G. Rotary Hospital, Vapi. All youth members and families are cordially invited.',
        attachment: 'Blood_Camp_Notice_11Nov.pdf',
      ),
      AnnouncementItem(
        id: 'ANN-02',
        title: 'SLPS Annual Sneha Milan & Cultural Night 2026 - Registration Open',
        priority: 'Important',
        pinned: true,
        publishedBy: 'Central Executive Committee',
        publishedDate: '08 Nov 2026',
        description:
            'We cordially invite all Leuva Patel community families to the Grand Sneha Milan & Cultural Festival on 28th November 2026 at Vapi Samaj Bhavan. Features traditional Kathiyawadi community dinner, folk dance, and student felicitation.',
        attachment: 'Sneha_Milan_Schedule_2026.pdf',
      ),
      AnnouncementItem(
        id: 'ANN-03',
        title: 'Higher Education Merit Scholarships 2026-27 Applications Invited',
        priority: 'Important',
        pinned: false,
        publishedBy: 'Shreeji Education Trust',
        publishedDate: '01 Nov 2026',
        description:
            'Applications are open for meritorious students scoring above 80% in 10th/12th or pursuing professional degrees (Engineering, Medical, Law, CA). Submit academic records online by 15th December 2026.',
        attachment: 'Scholarship_Criteria_2026.pdf',
      ),
      AnnouncementItem(
        id: 'ANN-04',
        title: 'Samaj Bhavan Renovated AC Banquet Hall Available for Booking',
        priority: 'Normal',
        pinned: false,
        publishedBy: 'Property & Infrastructure Committee',
        publishedDate: '25 Oct 2026',
        description:
            'The newly renovated air-conditioned Main Banquet Hall (capacity 1,200 persons) and dining pavilions are now open for family functions and weddings with 40% subsidized tariff for verified Samaj life members.',
        attachment: 'Hall_Booking_Tariff_2026.pdf',
      ),
    ];
    }

    // 10. Notifications
    _notifications = [
      NotificationItem(
        id: 'NOTIF-01',
        title: 'Urgent Blood Need',
        text: 'O- & B+ blood needed at Haria Rotary Hospital Vapi.',
        time: '25m ago',
        unread: true,
        targetTab: 'announcements',
      ),
      NotificationItem(
        id: 'NOTIF-02',
        title: 'Sneha Milan 2026 Registration',
        text: 'Confirm your family pass for the annual cultural gathering.',
        time: '3h ago',
        unread: true,
        targetTab: 'overview',
      ),
      NotificationItem(
        id: 'NOTIF-03',
        title: 'New Talent Match in IT',
        text: 'A candidate matching Software Engineer profile posted in Job Portal.',
        time: '1d ago',
        unread: true,
        targetTab: 'job',
      ),
    ];
    final readNotifIds = prefs.getStringList(_readNotificationsKey) ?? const [];
    if (readNotifIds.isNotEmpty) {
      for (final n in _notifications) {
        if (readNotifIds.contains(n.id)) {
          n.unread = false;
        }
      }
    }

    // 11. Events & Attendance Store
    final cachedEvents = prefs.getString(_eventsKey);
    if (cachedEvents != null) {
      try {
        final List decoded = jsonDecode(cachedEvents);
        _events = decoded.map((e) => EventItem.fromJson(e)).toList();
      } catch (_) {}
    }
    if (_events.isEmpty) {
      _events = [
        EventItem(
          id: 'EVT-2026-001',
          title: 'Annual Sneha Milan & Cultural Night 2026',
          description:
              'Grand annual Leuva Patel community gathering featuring traditional Kathiyawadi feast, folk music, Raas-Garba, and academic achievers felicitation.',
          date: '28 Nov 2026',
          startTime: '06:30 PM',
          venue: 'Main AC Auditorium, Samaj Bhavan, Vapi',
          status: 'Active Check-In',
          attendees: [
            AttendanceRecord(
              id: 'ATT-101',
              eventId: 'EVT-2026-001',
              memberId: 'SLPS-2026-1002',
              memberName: 'Rameshbhai B. Savani',
              memberPhone: '+91 98251 00002',
              memberVillage: 'Savarkundla',
              checkInTime: '06:15 PM',
              markedByName: 'Shri Pravinbhai Kakadiya',
              markedByRole: 'Committee Member',
            ),
            AttendanceRecord(
              id: 'ATT-102',
              eventId: 'EVT-2026-001',
              memberId: 'SLPS-2026-1003',
              memberName: 'Bhaveshbhai R. Gajera',
              memberPhone: '+91 98251 00004',
              memberVillage: 'Lathi',
              checkInTime: '06:22 PM',
              markedByName: 'Shri Pravinbhai Kakadiya',
              markedByRole: 'Committee Member',
            ),
            AttendanceRecord(
              id: 'ATT-103',
              eventId: 'EVT-2026-001',
              memberId: 'SLPS-2026-1004',
              memberName: 'Dineshbhai K. Radadiya',
              memberPhone: '+91 98251 00005',
              memberVillage: 'Gariadhar',
              checkInTime: '06:30 PM',
              markedByName: 'Shri Pravinbhai Kakadiya',
              markedByRole: 'Committee Member',
            ),
          ],
        ),
        EventItem(
          id: 'EVT-2026-002',
          title: 'Mega Blood Donation & Health Screening Camp',
          description:
              'Voluntary blood donation camp and comprehensive diagnostic screening in association with Haria Rotary Hospital Vapi. Free ECG and blood tests.',
          date: '11 Nov 2026',
          startTime: '09:00 AM',
          venue: 'Medical Wing, Ground Floor, Samaj Bhavan',
          status: 'Active Check-In',
          attendees: [
            AttendanceRecord(
              id: 'ATT-201',
              eventId: 'EVT-2026-002',
              memberId: 'SLPS-2026-1005',
              memberName: 'Hardik K. Dholakiya',
              memberPhone: '+91 98251 00008',
              memberVillage: 'Amreli',
              checkInTime: '09:10 AM',
              markedByName: 'Committee Officer',
              markedByRole: 'Committee Member',
            ),
            AttendanceRecord(
              id: 'ATT-2026-202',
              eventId: 'EVT-2026-002',
              memberId: 'SLPS-2026-1006',
              memberName: 'Kevin B. Savani',
              memberPhone: '+91 97230 44556',
              memberVillage: 'Savarkundla',
              checkInTime: '09:25 AM',
              markedByName: 'Committee Officer',
              markedByRole: 'Committee Member',
            ),
          ],
        ),
        EventItem(
          id: 'EVT-2026-003',
          title: 'Youth Higher Education & Career Conclave 2026',
          description:
              'Orientation on Engineering, Medical, CA, and IT career roadmaps, domestic & foreign scholarships, and student mentoring by community professionals.',
          date: '05 Dec 2026',
          startTime: '10:00 AM',
          venue: 'Conference Hall 2, Patel Complex, Chala',
          status: 'Upcoming',
          attendees: [],
        ),
      ];
      await prefs.setString(
        _eventsKey,
        jsonEncode(_events.map((e) => e.toJson()).toList()),
      );
    }
  }

  Future<void> setLoggedInUser(Member member) async {
    _sessionEpoch++;
    final epoch = _sessionEpoch;
    _currentUser = member;
    _currentFamilyMember = null;
    final prefs = await SharedPreferences.getInstance();
    if (epoch != _sessionEpoch) return;
    await prefs.setString(_sessionUserKey, jsonEncode(member.toJson()));
    await prefs.remove(_sessionFamilyKey);
    notifyListeners();
    unawaited(
      FcmService.instance.syncTokenWithBackend(
        overrideMemberId: member.id,
        overrideRole: member.role,
      ),
    );
    try {
      await syncFamilyMembersFromSheets(headMemberId: member.id)
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  Future<void> setLoggedInFamilyMember(
    FamilyMember familyMember,
    Member headMember,
  ) async {
    _sessionEpoch++;
    final epoch = _sessionEpoch;
    final resolvedHeadId = familyMember.headMemberId.isNotEmpty
        ? familyMember.headMemberId
        : headMember.id;
    final normalizedFamily = familyMember.copyWith(
      headMemberId: resolvedHeadId,
      headMemberName: familyMember.headMemberName.isNotEmpty
          ? familyMember.headMemberName
          : headMember.fullName,
      nativePlace: familyMember.nativePlace.isNotEmpty
          ? familyMember.nativePlace
          : headMember.nativePlace,
    );
    _currentUser = headMember;
    _currentFamilyMember = normalizedFamily;
    final prefs = await SharedPreferences.getInstance();
    if (epoch != _sessionEpoch) return;
    await prefs.setString(_sessionUserKey, jsonEncode(headMember.toJson()));
    await prefs.setString(
      _sessionFamilyKey,
      jsonEncode(normalizedFamily.toJson()),
    );
    // Ensure this family member is present in local family cache
    final idx = _familyMembers.indexWhere(
      (f) => f.id.toUpperCase() == normalizedFamily.id.toUpperCase(),
    );
    if (idx != -1) {
      _familyMembers[idx] = normalizedFamily;
    } else {
      _familyMembers.add(normalizedFamily);
    }
    await prefs.setString(
      _familyKey,
      jsonEncode(_familyMembers.map((e) => e.toJson()).toList()),
    );
    notifyListeners();
    unawaited(
      FcmService.instance.syncTokenWithBackend(
        overrideMemberId: normalizedFamily.id,
        overrideRole: normalizedFamily.role,
      ),
    );
    try {
      await syncFamilyMembersFromSheets(headMemberId: headMember.id)
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// Generates the next Head Membership ID in `SLPS001`..`SLPS999`+ format
  /// (reserving `1..576` for the 2026 receipt list; new members start at `SLPS577`).
  String generateNextMemberId() {
    var maxNum = 576;
    for (final m in _allMembers) {
      final match = RegExp(r'^SLPS(\d+)$', caseSensitive: false)
          .firstMatch(m.id.trim());
      if (match != null) {
        final n = int.tryParse(match.group(1)!) ?? 0;
        if (n < 1000 && n > maxNum) maxNum = n;
      }
    }
    return 'SLPS${(maxNum + 1).toString().padLeft(3, '0')}';
  }

  /// Generates the next permanent Family Member ID in `S<headNum><A/B/C...>` format
  /// (e.g. for head `SLPS-2026-1528`, generates `S1528A`, `S1528B`, ...).
  String generateNextFamilyMemberId(String headMemberId) {
    final m = RegExp(r'(\d+)$').firstMatch(headMemberId.trim());
    final headNum = m?.group(1) ?? headMemberId.replaceAll(RegExp(r'\D'), '');
    final prefix = 'S${headNum.isNotEmpty ? headNum : "0000"}';
    final existing = familyMembersStrictlyForHead(headMemberId)
        .map((f) => f.id.trim().toUpperCase())
        .toSet();
    String indexToAlpha(int n) {
      var cur = n;
      var out = '';
      do {
        out = String.fromCharCode(65 + (cur % 26)) + out;
        cur = (cur ~/ 26) - 1;
      } while (cur >= 0);
      return out;
    }

    for (var i = 0; i < 702; i++) {
      final candidate = '$prefix${indexToAlpha(i)}';
      if (!existing.contains(candidate.toUpperCase())) {
        return candidate;
      }
    }
    return '$prefix${DateTime.now().millisecondsSinceEpoch}';
  }

  List<String> _diffMemberFields(Member before, Member after) {
    final changed = <String>[];
    if (before.firstName != after.firstName ||
        before.middleName != after.middleName ||
        before.lastName != after.lastName) {
      changed.add('Name');
    }
    if (before.phone != after.phone) changed.add('Phone');
    if (before.email != after.email) changed.add('Email');
    if (before.dateOfBirth != after.dateOfBirth) changed.add('DOB');
    if (before.gender != after.gender) changed.add('Gender');
    if (before.maritalStatus != after.maritalStatus) {
      changed.add('Marital Status');
    }
    if (before.bloodGroup != after.bloodGroup) changed.add('Blood Group');
    if (before.occupation != after.occupation) changed.add('Occupation');
    if (before.qualification != after.qualification) {
      changed.add('Qualification');
    }
    if (before.nativePlace != after.nativePlace) changed.add('Native Place');
    if (before.role != after.role) {
      changed.add('Role (${before.role} -> ${after.role})');
    }
    if (before.avatar != after.avatar) {
      changed.add(after.avatar.isEmpty ? 'Photo Removed' : 'Profile Photo');
    }
    if (before.verified != after.verified) {
      changed.add('Verified (${after.verified})');
    }
    if (before.permanentAddress.house != after.permanentAddress.house ||
        before.permanentAddress.street != after.permanentAddress.street ||
        before.permanentAddress.city != after.permanentAddress.city ||
        before.permanentAddress.district != after.permanentAddress.district ||
        before.permanentAddress.state != after.permanentAddress.state ||
        before.permanentAddress.pincode != after.permanentAddress.pincode) {
      changed.add('Permanent Address');
    }
    if (before.nativeAddress.house != after.nativeAddress.house ||
        before.nativeAddress.street != after.nativeAddress.street ||
        before.nativeAddress.city != after.nativeAddress.city ||
        before.nativeAddress.district != after.nativeAddress.district ||
        before.nativeAddress.state != after.nativeAddress.state ||
        before.nativeAddress.pincode != after.nativeAddress.pincode) {
      changed.add('Native Address');
    }
    return changed;
  }

  Future<Map<String, dynamic>> updateCurrentUser(Member updated) async {
    final previous = _currentUser;
    _currentUser = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionUserKey, jsonEncode(updated.toJson()));

    final idx = _allMembers.indexWhere((m) => m.id == updated.id);
    if (idx != -1) {
      _allMembers[idx] = updated;
      await prefs.setString(
        _membersListKey,
        jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
      );
    }
    notifyListeners();

    if (previous != null) {
      final changed = _diffMemberFields(previous, updated);
      final roleTampered = previous.role != updated.role && !isUserAdmin;
      final verTampered = previous.verified != updated.verified && !isUserAdmin;
      if (roleTampered || verTampered) {
        unawaited(
          recordAuditLog(
            action: 'UNAUTHORIZED_ACTION',
            actor: '${updated.fullName} (${updated.id})',
            details:
                'Suspicious self-privilege change attempt: ${changed.join(", ")}',
            category: 'security',
            suspicious: true,
          ),
        );
      } else if (changed.isNotEmpty) {
        unawaited(
          recordAuditLog(
            action: 'UPDATE_SELF_PROFILE',
            actor: '${updated.fullName} (${updated.id})',
            details:
                '${updated.fullName} (${updated.id}) edited profile: ${changed.join(", ")}',
            category: 'profile',
            suspicious: false,
          ),
        );
      }

      try {
        final res = await SheetApiService.instance.updateMember(
          memberData: {
            'member_id': updated.id,
            'first_name': updated.firstName,
            'middle_name': updated.middleName,
            'last_name': updated.lastName,
            'phone': updated.phone,
            'email': updated.email,
            'gender': updated.gender,
            'marital_status': updated.maritalStatus,
            'dob': updated.dateOfBirth,
            'blood_group': updated.bloodGroup,
            'occupation': updated.occupation,
            'qualification': updated.qualification,
            'native_place': updated.nativePlace,
            'city': updated.permanentAddress.city,
            'district': updated.permanentAddress.district,
            'state': updated.permanentAddress.state,
            'pincode': updated.permanentAddress.pincode,
            'permanent_address': updated.permanentAddress.toJson(),
            'native_address': updated.nativeAddress.toJson(),
            'avatar': updated.avatar,
          },
          adminId: updated.id,
        );
        if (res['status'] == 'success') {
          if (res['member'] is Map) {
            final serverMember = Member.fromJson(
              Map<String, dynamic>.from(res['member'] as Map),
            );
            _currentUser = serverMember;
            await prefs.setString(
              _sessionUserKey,
              jsonEncode(serverMember.toJson()),
            );
            final sIdx = _allMembers.indexWhere((m) => m.id == serverMember.id);
            if (sIdx != -1) {
              _allMembers[sIdx] = serverMember;
              await prefs.setString(
                _membersListKey,
                jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
              );
            }
            notifyListeners();
          }
          return {
            'success': true,
            'message': res['message']?.toString() ?? 'Profile updated successfully.',
          };
        }
        return {
          'success': false,
          'message': res['message']?.toString() ??
              'Could not sync profile changes with the server.',
        };
      } catch (_) {
        return {
          'success': false,
          'message': 'Network error. Changes saved locally and will need syncing.',
        };
      }
    }
    return {'success': true, 'message': 'Profile updated.'};
  }

  Future<void> addFamilyMember(FamilyMember member) =>
      ProcessingController.run(() async {
        _familyMembers.add(member);
        _invalidateDerivedCaches();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _familyKey,
          jsonEncode(_familyMembers.map((e) => e.toJson()).toList()),
        );
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .upsertFamilyMember(member.toJson());
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'ADD_FAMILY_MEMBER',
          actor: activeActorLabel,
          details:
              'Added family member ${member.name} (${member.relation}) for ${member.headMemberName.isNotEmpty ? member.headMemberName : member.headMemberId}',
          category: 'family',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> updateFamilyMember(FamilyMember member) =>
      ProcessingController.run(() async {
        final idx = _familyMembers.indexWhere((f) => f.id == member.id);
        if (idx != -1) {
          _familyMembers[idx] = member;
          _invalidateDerivedCaches();
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _familyKey,
            jsonEncode(_familyMembers.map((e) => e.toJson()).toList()),
          );
          if (_currentFamilyMember != null &&
              _currentFamilyMember!.id.toUpperCase() ==
                  member.id.toUpperCase()) {
            _currentFamilyMember = member;
            await prefs.setString(
              _sessionFamilyKey,
              jsonEncode(member.toJson()),
            );
            notifyListeners();
          }
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance
                .upsertFamilyMember(member.toJson());
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_FAMILY_MEMBER',
            actor: activeActorLabel,
            details:
                'Updated family member ${member.name} (${member.relation}) under ${member.headMemberId}',
            category: 'family',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<bool> adminUpdateFamilyMemberRole(
    FamilyMember familyMember,
    String newRole,
  ) =>
      ProcessingController.run(() async {
        if (!isUserAdmin) return false;
        final canonicalRole = FamilyMember.normalizeRole(newRole);
        final updated = familyMember.copyWith(role: canonicalRole);
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .upsertFamilyMember(updated.toJson());
          if (res['status'] == 'error') {
            return false;
          }
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        final idx = _familyMembers.indexWhere(
          (f) => f.id.toUpperCase() == familyMember.id.toUpperCase(),
        );
        if (idx != -1) {
          _familyMembers[idx] = updated;
        } else {
          _familyMembers.add(updated);
        }
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _familyKey,
          jsonEncode(_familyMembers.map((e) => e.toJson()).toList()),
        );
        if (_currentFamilyMember != null &&
            _currentFamilyMember!.id.toUpperCase() ==
                updated.id.toUpperCase()) {
          _currentFamilyMember = updated;
          await prefs.setString(
            _sessionFamilyKey,
            jsonEncode(updated.toJson()),
          );
        }
        _invalidateDerivedCaches();
        notifyListeners();
        await recordAuditLog(
          action: 'UPDATE_FAMILY_ROLE',
          actor: activeActorLabel,
          details:
              'Changed family member ${updated.name} (${updated.id}) role to $canonicalRole',
          category: 'role',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
        return true;
      });

  Future<void> deleteFamilyMember(String id) =>
      ProcessingController.run(() async {
        String headId = '';
        String famName = id;
        for (final f in _familyMembers) {
          if (f.id == id) {
            headId = f.headMemberId;
            famName = f.name.isNotEmpty ? '${f.name} ($id)' : id;
            break;
          }
        }
        _familyMembers.removeWhere((f) => f.id == id);
        _invalidateDerivedCaches();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _familyKey,
          jsonEncode(_familyMembers.map((e) => e.toJson()).toList()),
        );
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.deleteFamilyMemberRemote(
            familyId: id,
            headMemberId: headId,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_FAMILY_MEMBER',
          actor: activeActorLabel,
          details: 'Deleted family member $famName under $headId',
          category: 'family',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<bool> syncFamilyMembersFromSheets({
    String? headMemberId,
    bool notify = true,
  }) async {
    final epoch = _sessionEpoch;
    try {
      final remoteList =
          await SheetApiService.instance.getFamilyMembers(headMemberId: headMemberId);
      if (remoteList == null) return false;
      if (epoch != _sessionEpoch) return false;

      final parsed = <FamilyMember>[];
      for (final item in remoteList) {
        try {
          if (item is Map<String, dynamic>) {
            parsed.add(FamilyMember.fromJson(item));
          } else if (item is Map) {
            parsed.add(FamilyMember.fromJson(Map<String, dynamic>.from(item)));
          }
        } catch (_) {}
      }

      if (headMemberId != null && headMemberId.trim().isNotEmpty) {
        final target = headMemberId.trim().toLowerCase();
        _familyMembers.removeWhere(
          (f) => f.headMemberId.trim().toLowerCase() == target,
        );
        _familyMembers.addAll(parsed);
      } else {
        _familyMembers = parsed;
      }
      _cachedFamilyCountByHead = null;

      final prefs = await SharedPreferences.getInstance();
      final encodedFamily = await _encodeJsonAsync(
        _familyMembers.map((e) => e.toJson()).toList(),
      );
      var anyChanged = await _writeStringIfChanged(
        prefs,
        _familyKey,
        encodedFamily,
      );
      if (_currentFamilyMember != null) {
        final activeId = _currentFamilyMember!.id.toUpperCase();
        final match = _familyMembers.where(
          (f) => f.id.toUpperCase() == activeId,
        );
        if (match.isNotEmpty) {
          final fresh = match.first;
          if (fresh.role != _currentFamilyMember!.role ||
              fresh.name != _currentFamilyMember!.name) {
            _currentFamilyMember = fresh;
            await _writeStringIfChanged(
              prefs,
              _sessionFamilyKey,
              jsonEncode(fresh.toJson()),
            );
            anyChanged = true;
            if (notify) notifyListeners();
          }
        }
      }
      return anyChanged;
    } catch (_) {}
    return false;
  }

  Future<void> addBusiness(BusinessItem business) =>
      ProcessingController.run(() async {
        _businesses.insert(0, business);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _businessesKey,
          jsonEncode(_businesses.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res =
              await SheetApiService.instance.upsertBusiness(business.toJson());
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'ADD_BUSINESS',
          actor: activeActorLabel,
          details: 'Added business "${business.name}" (${business.category})',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> updateBusiness(BusinessItem business) =>
      ProcessingController.run(() async {
        final idx = _businesses.indexWhere((b) => b.id == business.id);
        if (idx != -1) {
          _businesses[idx] = business;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _businessesKey,
            jsonEncode(_businesses.map((e) => e.toJson()).toList()),
          );
          notifyListeners();
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance
                .upsertBusiness(business.toJson());
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_BUSINESS',
            actor: activeActorLabel,
            details: 'Updated business "${business.name}" (${business.id})',
            category: 'ecosystem',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<void> deleteBusiness(String id) =>
      ProcessingController.run(() async {
        final existing = _businesses.where((b) => b.id == id).toList();
        final bizName =
            existing.isNotEmpty ? '"${existing.first.name}" ($id)' : id;
        _businesses.removeWhere((b) => b.id == id);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _businessesKey,
          jsonEncode(_businesses.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .deleteBusinessRemote(id, actorId: activeActorId);
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_BUSINESS',
          actor: activeActorLabel,
          details: 'Deleted business $bizName',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> addJobProfile(JobProfile job) =>
      ProcessingController.run(() async {
        _jobs.insert(0, job);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _jobsKey,
          jsonEncode(_jobs.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.upsertJob(job.toJson());
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'ADD_JOB',
          actor: activeActorLabel,
          details: 'Added job profile "${job.name} - ${job.position}"',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> updateJobProfile(JobProfile job) =>
      ProcessingController.run(() async {
        final idx = _jobs.indexWhere((j) => j.id == job.id);
        if (idx != -1) {
          _jobs[idx] = job;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _jobsKey,
            jsonEncode(_jobs.map((e) => e.toJson()).toList()),
          );
          notifyListeners();
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance.upsertJob(job.toJson());
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_JOB',
            actor: activeActorLabel,
            details: 'Updated job profile "${job.name}" (${job.id})',
            category: 'ecosystem',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<void> deleteJobProfile(String id) =>
      ProcessingController.run(() async {
        final existing = _jobs.where((j) => j.id == id).toList();
        final label = existing.isNotEmpty ? '"${existing.first.name}" ($id)' : id;
        _jobs.removeWhere((j) => j.id == id);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _jobsKey,
          jsonEncode(_jobs.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .deleteJobRemote(id, actorId: activeActorId);
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_JOB',
          actor: activeActorLabel,
          details: 'Deleted job profile $label',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> addMatrimonialProfile(MatrimonialProfile profile) =>
      ProcessingController.run(() async {
        _matrimonialProfiles.insert(0, profile);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _matrimonialKey,
          jsonEncode(_matrimonialProfiles.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .upsertMatrimonial({
                ...profile.toJson(),
                'actor_id': activeActorId,
              });
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'ADD_MATRIMONIAL',
          actor: activeActorLabel,
          details: 'Added matrimonial profile "${profile.name}"',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> updateMatrimonialProfile(MatrimonialProfile profile) =>
      ProcessingController.run(() async {
        final idx = _matrimonialProfiles.indexWhere((m) => m.id == profile.id);
        if (idx != -1) {
          _matrimonialProfiles[idx] = profile;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _matrimonialKey,
            jsonEncode(_matrimonialProfiles.map((e) => e.toJson()).toList()),
          );
          notifyListeners();
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance
                .upsertMatrimonial({
                  ...profile.toJson(),
                  'actor_id': activeActorId,
                });
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_MATRIMONIAL',
            actor: activeActorLabel,
            details: 'Updated matrimonial profile "${profile.name}" (${profile.id})',
            category: 'ecosystem',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<void> deleteMatrimonialProfile(String id) =>
      ProcessingController.run(() async {
        final existing = _matrimonialProfiles.where((m) => m.id == id).toList();
        final label = existing.isNotEmpty ? '"${existing.first.name}" ($id)' : id;
        _matrimonialProfiles.removeWhere((m) => m.id == id);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _matrimonialKey,
          jsonEncode(_matrimonialProfiles.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance
              .deleteMatrimonialRemote(id, actorId: activeActorId);
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_MATRIMONIAL',
          actor: activeActorLabel,
          details: 'Deleted matrimonial profile $label',
          category: 'ecosystem',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> logout() async {
    _sessionEpoch++;
    if (_currentUser != null || _isAdminSession) {
      final who = activeActorLabel;
      unawaited(
        recordAuditLog(
          action: 'LOGOUT',
          actor: who,
          details: '$who signed out of the app',
          category: 'auth',
          suspicious: false,
        ),
      );
    }
    unawaited(FcmService.instance.unregisterCurrentToken());
    _currentUser = null;
    _currentFamilyMember = null;
    _isAdminSession = false;
    _myAttendedEvents.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionUserKey);
      await prefs.remove(_sessionFamilyKey);
      await prefs.remove(_adminSessionKey);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> upsertMemberInCache(Member member) async {
    final idx = _allMembers.indexWhere((m) => m.id == member.id || m.phone == member.phone);
    if (idx != -1) {
      _allMembers[idx] = member;
    } else {
      _allMembers.insert(0, member);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _membersListKey,
      jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<Member> registerNewMember({
    String? memberId,
    required String firstName,
    required String middleName,
    required String lastName,
    required String phone,
    required String email,
    required String dob,
    required String gender,
    required String maritalStatus,
    required String bloodGroup,
    required String occupation,
    required String qualification,
    required Address permanentAddress,
    required Address nativeAddress,
    bool verified = false,
    bool phoneVerified = false,
  }) async {
    final newId = (memberId != null && memberId.isNotEmpty)
        ? memberId
        : generateNextMemberId();
    final newMember = Member(
      id: newId,
      firstName: firstName,
      middleName: middleName,
      lastName: lastName,
      phone: phone,
      email: email,
      dateOfBirth: dob,
      gender: gender,
      maritalStatus: maritalStatus,
      bloodGroup: bloodGroup,
      occupation: occupation,
      qualification: qualification,
      nativePlace: nativeAddress.city,
      verified: verified,
      phoneVerified: phoneVerified,
      permanentAddress: permanentAddress,
      nativeAddress: nativeAddress,
    );

    await upsertMemberInCache(newMember);
    return newMember;
  }

  // ==========================================
  // ADMIN DATA OPERATIONS
  // ==========================================

  Future<Map<String, dynamic>> adminAddMember(Member member) =>
      ProcessingController.run(() async {
        final targetRole = Member.normalizeRole(
          member.role,
          membershipType: member.membershipType,
        );
        if (!canAssignRole(targetRole)) {
          await recordAuditLog(
            action: 'CHIEF_ADMIN_ONLY',
            actor: activeActorLabel,
            details:
                'Blocked attempt to add member "${member.fullName}" with Admin role',
            category: 'security',
            suspicious: true,
          );
          return {
            'success': false,
            'message': 'Only Chief Admin (SLPS) can assign the Admin role.',
          };
        }

        var savedMember = member.copyWith(role: targetRole);
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.registerMember(
            firstName: savedMember.firstName,
            middleName: savedMember.middleName,
            lastName: savedMember.lastName,
            phone: savedMember.phone,
            email: savedMember.email,
            role: savedMember.role,
            gender: savedMember.gender,
            dob: savedMember.dateOfBirth,
            bloodGroup: savedMember.bloodGroup,
            occupation: savedMember.occupation,
            qualification: savedMember.qualification,
            nativePlace: savedMember.nativePlace,
            city: savedMember.permanentAddress.city.isNotEmpty
                ? savedMember.permanentAddress.city
                : 'Vapi',
            adminCreated: true,
            adminId: activeActorId,
          );
          if (res['status'] == 'error') {
            return {
              'success': false,
              'message': res['message']?.toString() ?? 'Unable to add member.',
            };
          }
          remoteOk = res['status'] == 'success';
          if (res['member'] is Map) {
            final map = Map<String, dynamic>.from(res['member'] as Map);
            final remoteId = (map['id'] ?? map['member_id'] ?? '').toString().trim();
            final remoteMember = Member.fromJson(map);
            savedMember = remoteMember.copyWith(
              id: remoteId.isNotEmpty ? remoteId : savedMember.id,
              membershipType: savedMember.membershipType,
              verified: true,
            );
          }
        } catch (_) {}

        _allMembers.removeWhere((m) => m.id == savedMember.id);
        _allMembers.insert(0, savedMember);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _membersListKey,
          jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
        );
        await recordAuditLog(
          action: 'REGISTER_MEMBER',
          actor: activeActorLabel,
          details:
              'Added member ${savedMember.fullName} (${savedMember.id}, Role: ${savedMember.role})',
          category: 'member',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
        notifyListeners();
        return {'success': true, 'member': savedMember};
      });

  Future<Map<String, dynamic>> adminUpdateMember(Member member) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == member.id);
        if (idx == -1) {
          return {'success': false, 'message': 'Member not found.'};
        }
        final existing = _allMembers[idx];
        final previousRole = Member.normalizeRole(
          existing.role,
          membershipType: existing.membershipType,
        );
        final nextRole = Member.normalizeRole(
          member.role,
          membershipType: member.membershipType,
        );

        if (previousRole != nextRole && !canAssignRole(nextRole, targetMember: existing)) {
          await recordAuditLog(
            action: 'CHIEF_ADMIN_ONLY',
            actor: activeActorLabel,
            details:
                'Blocked attempt to change ${existing.fullName} (${existing.id}) role ($previousRole -> $nextRole)',
            category: 'security',
            suspicious: true,
          );
          return {
            'success': false,
            'message': 'Only Chief Admin (SLPS) can assign or modify the Admin role.',
          };
        }

        final updated = member.copyWith(role: nextRole);
        final changedFields = _diffMemberFields(existing, updated);
        _allMembers[idx] = updated;
        final prefs = await SharedPreferences.getInstance();
        if (_currentUser?.id == updated.id) {
          _currentUser = updated;
          await prefs.setString(_sessionUserKey, jsonEncode(_currentUser!.toJson()));
        }
        await prefs.setString(
          _membersListKey,
          jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
        );
        notifyListeners();

        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.updateMember(
            memberData: {
              'member_id': updated.id,
              'first_name': updated.firstName,
              'middle_name': updated.middleName,
              'last_name': updated.lastName,
              'phone': updated.phone,
              'email': updated.email,
              'role': nextRole,
              'gender': updated.gender,
              'marital_status': updated.maritalStatus,
              'dob': updated.dateOfBirth,
              'blood_group': updated.bloodGroup,
              'occupation': updated.occupation,
              'qualification': updated.qualification,
              'native_place': updated.nativePlace,
              'city': updated.permanentAddress.city,
              'district': updated.permanentAddress.district,
              'state': updated.permanentAddress.state,
              'pincode': updated.permanentAddress.pincode,
              'permanent_address': updated.permanentAddress.toJson(),
              'native_address': updated.nativeAddress.toJson(),
              'avatar': updated.avatar,
              'verified': updated.verified,
            },
            adminId: activeActorId,
          );
          remoteOk = res['status'] == 'success';
          if (res['status'] == 'error' &&
              previousRole != nextRole &&
              (res['message']?.toString().contains('Unknown action') ?? false)) {
            final roleRes = await SheetApiService.instance.updateMemberRole(
              memberId: updated.id,
              newRole: nextRole,
              adminId: activeActorId,
            );
            remoteOk = roleRes['status'] == 'success';
          }
        } catch (_) {}

        await recordAuditLog(
          action: 'UPDATE_MEMBER',
          actor: activeActorLabel,
          details:
              'Updated ${updated.fullName} (${updated.id})${changedFields.isNotEmpty ? ': ${changedFields.join(", ")}' : ''}',
          category: 'member',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );

        return {'success': true, 'member': updated};
      });

  Future<Map<String, dynamic>> updateMemberAvatar({
    required String memberId,
    required String avatarDataUri,
  }) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        Member? target = idx != -1 ? _allMembers[idx] : null;
        if (target == null && _currentUser?.id == memberId) {
          target = _currentUser;
        }
        if (target == null) {
          return {'success': false, 'message': 'Member not found.'};
        }

        final updated = target.copyWith(avatar: avatarDataUri);
        final prefs = await SharedPreferences.getInstance();
        if (idx != -1) {
          _allMembers[idx] = updated;
          await prefs.setString(
            _membersListKey,
            jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
          );
        }
        if (_currentUser?.id == memberId) {
          _currentUser = updated;
          await prefs.setString(_sessionUserKey, jsonEncode(updated.toJson()));
        }
        notifyListeners();

        try {
          final res = await SheetApiService.instance.updateMember(
            memberData: {
              'member_id': memberId,
              'avatar': avatarDataUri,
            },
            adminId: activeActorId,
          );
          if (res['status'] == 'success') {
            await recordAuditLog(
              action: avatarDataUri.isEmpty
                  ? 'REMOVE_MEMBER_PHOTO'
                  : 'UPDATE_MEMBER_PHOTO',
              actor: activeActorLabel,
              details:
                  '${avatarDataUri.isEmpty ? "Removed" : "Updated"} profile photo for ${updated.fullName} ($memberId)',
              category: 'profile',
              suspicious: false,
              backendAlreadyLogs: true,
            );
            return {
              'success': true,
              'message': avatarDataUri.isEmpty
                  ? 'Profile photo removed.'
                  : 'Profile photo saved successfully!',
            };
          }
          return {
            'success': false,
            'message': res['message']?.toString() ??
                'Failed to sync profile photo with server.',
          };
        } catch (_) {
          return {
            'success': false,
            'message': 'Network error while saving profile photo.',
          };
        }
      });

  Future<Map<String, dynamic>> adminDeleteMember(String memberId) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        final phone = idx != -1 ? _allMembers[idx].phone : '';
        final targetLabel = idx != -1
            ? '${_allMembers[idx].fullName} ($memberId)'
            : memberId;
        final wasAdminOrChief = idx != -1 &&
            (_allMembers[idx].isAdminRole ||
                _allMembers[idx].isChiefAdminMember);

        final res = await SheetApiService.instance.deleteMember(
          memberId: memberId,
          phone: phone,
          adminId: activeActorId,
        );

        final status = res['status']?.toString() ?? '';
        final code = res['code']?.toString() ?? '';
        if (status == 'success' || code == 'MEMBER_NOT_FOUND') {
          _allMembers.removeWhere((m) => m.id == memberId);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _membersListKey,
            jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
          );
          await recordAuditLog(
            action: 'DELETE_MEMBER',
            actor: activeActorLabel,
            details: 'Deleted member $targetLabel',
            category: wasAdminOrChief && !isChiefAdmin ? 'security' : 'member',
            suspicious: wasAdminOrChief && !isChiefAdmin,
            backendAlreadyLogs: status == 'success',
          );
          notifyListeners();
          return {
            'success': true,
            'message': res['message']?.toString() ?? 'Member deleted from database.',
          };
        }

        return {
          'success': false,
          'message': res['message']?.toString() ??
              'Unable to delete member from database. Please try again.',
        };
      });

  Future<Map<String, dynamic>> adminResetMemberPassword(String memberId) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        final phone = idx != -1 ? _allMembers[idx].phone : '';
        final targetLabel = idx != -1
            ? '${_allMembers[idx].fullName} ($memberId)'
            : memberId;

        final res = await SheetApiService.instance.resetMemberPassword(
          memberId: memberId,
          phone: phone,
          adminId: activeActorId,
        );

        if (res['status'] == 'success') {
          await recordAuditLog(
            action: 'RESET_PASSWORD',
            actor: activeActorLabel,
            details: 'Reset password to default for $targetLabel',
            category: 'auth',
            suspicious: false,
            backendAlreadyLogs: true,
          );
          return {
            'success': true,
            'message': res['message']?.toString() ??
                'Password reset to default (Date of Birth in ddmmyyyy format).',
          };
        }

        return {
          'success': false,
          'message': res['message']?.toString() ??
              'Unable to reset member password right now.',
        };
      });

  Future<Map<String, dynamic>> adminSetMemberPassword(
    String memberId,
    String newPassword,
  ) =>
      ProcessingController.run(() async {
        final trimmed = newPassword.trim();
        if (trimmed.isEmpty) {
          return {'success': false, 'message': 'Password cannot be empty.'};
        }
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        final phone = idx != -1 ? _allMembers[idx].phone : '';
        final targetLabel = idx != -1
            ? '${_allMembers[idx].fullName} ($memberId)'
            : memberId;

        final res = await SheetApiService.instance.resetMemberPassword(
          memberId: memberId,
          phone: phone,
          adminId: activeActorId,
          newPassword: trimmed,
        );

        if (res['status'] == 'success') {
          await recordAuditLog(
            action: 'CHIEF_ADMIN_SET_PASSWORD',
            actor: activeActorLabel,
            details: 'Chief Admin updated password for $targetLabel',
            category: 'auth',
            suspicious: false,
            backendAlreadyLogs: true,
          );
          return {
            'success': true,
            'message': res['message']?.toString() ??
                'Password updated successfully.',
          };
        }

        return {
          'success': false,
          'message': res['message']?.toString() ??
              'Unable to update member password right now.',
        };
      });

  Future<void> adminToggleMemberVerification(String memberId, bool verified) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        if (idx != -1) {
          final target = _allMembers[idx];
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance.updateMemberVerification(
              memberId: memberId,
              verified: verified,
              adminId: activeActorId,
            );
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          _allMembers[idx] = target.copyWith(verified: verified);
          final prefs = await SharedPreferences.getInstance();
          if (_currentUser?.id == memberId) {
            _currentUser = _allMembers[idx];
            await prefs.setString(_sessionUserKey, jsonEncode(_currentUser!.toJson()));
          }
          await prefs.setString(
            _membersListKey,
            jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
          );
          await recordAuditLog(
            action: 'UPDATE_VERIFICATION',
            actor: activeActorLabel,
            details:
                '${verified ? "Approved & verified" : "Unverified"} ${target.fullName} ($memberId)',
            category: 'role',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
          notifyListeners();
        }
      });

  Future<bool> _saveAnnouncementsToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return _writeStringIfChanged(
      prefs,
      _announcementsKey,
      jsonEncode(_announcements.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> adminBroadcastAnnouncement(
    AnnouncementItem announcement, {
    String targetRole = 'all',
    bool isDraft = false,
    bool? postToFacebook,
    bool? postToInstagram,
  }) =>
      ProcessingController.run(() async {
        _announcements.insert(0, announcement);
        if (!isDraft) {
          _notifications.insert(
            0,
            NotificationItem(
              id: 'NOTIF-${DateTime.now().millisecondsSinceEpoch}',
              title: 'New Official Announcement',
              text: announcement.title,
              time: 'Just now',
              unread: true,
              targetTab: 'announcements',
            ),
          );
        }
        await _saveAnnouncementsToPrefs();
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.publishNotice(
            noticeId: announcement.id,
            title: announcement.title,
            description: announcement.description,
            priority: announcement.priority,
            pinned: announcement.pinned,
            publishedBy: announcement.publishedBy,
            targetRole: targetRole,
            status: isDraft ? 'draft' : 'published',
            publishedDate: announcement.publishedDate,
            imageUrl: announcement.imageUrl,
            attachment: announcement.attachment,
            attachmentName: announcement.attachmentName,
            linkUrl: announcement.linkUrl,
            postToFacebook: isDraft ? false : postToFacebook,
            postToInstagram: isDraft ? false : postToInstagram,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'PUBLISH_NOTICE',
          actor: activeActorLabel,
          details:
              '${isDraft ? "Saved draft" : "Published"} notice "${announcement.title}" (${announcement.priority})',
          category: 'notice',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> adminUpdateAnnouncement(
    AnnouncementItem announcement, {
    String targetRole = 'all',
    bool isDraft = false,
  }) =>
      ProcessingController.run(() async {
        final idx = _announcements.indexWhere((a) => a.id == announcement.id);
        if (idx != -1) {
          _announcements[idx] = announcement;
          await _saveAnnouncementsToPrefs();
          notifyListeners();
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance.updateNotice(
              noticeId: announcement.id,
              title: announcement.title,
              description: announcement.description,
              priority: announcement.priority,
              pinned: announcement.pinned,
              publishedBy: announcement.publishedBy,
              targetRole: targetRole,
              status: isDraft ? 'draft' : 'published',
              adminId: activeActorId,
              imageUrl: announcement.imageUrl,
              attachment: announcement.attachment,
              attachmentName: announcement.attachmentName,
              linkUrl: announcement.linkUrl,
            );
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_NOTICE',
            actor: activeActorLabel,
            details: 'Updated notice "${announcement.title}" (${announcement.id})',
            category: 'notice',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<void> adminDeleteAnnouncement(String id) =>
      ProcessingController.run(() async {
        final existing = _announcements.where((a) => a.id == id).toList();
        final label =
            existing.isNotEmpty ? '"${existing.first.title}" ($id)' : id;
        _announcements.removeWhere((a) => a.id == id);
        await _saveAnnouncementsToPrefs();
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.deleteNotice(
            noticeId: id,
            adminId: activeActorId,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_NOTICE',
          actor: activeActorLabel,
          details: 'Deleted notice $label',
          category: 'notice',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  // ==========================================
  // ROLE MANAGEMENT (Admin Authority)
  // ==========================================

  Future<Map<String, dynamic>> adminChangeMemberRole(
    String memberId,
    String newRole,
  ) =>
      ProcessingController.run(() async {
        final idx = _allMembers.indexWhere((m) => m.id == memberId);
        if (idx == -1) {
          return {'success': false, 'message': 'Member not found.'};
        }

        final targetMember = _allMembers[idx];
        final canonicalRole = Member.normalizeRole(
          newRole,
          membershipType: targetMember.membershipType,
        );

        if (!canAssignRole(canonicalRole, targetMember: targetMember)) {
          await recordAuditLog(
            action: 'CHIEF_ADMIN_ONLY',
            actor: activeActorLabel,
            details:
                'Blocked unauthorized role change on ${targetMember.fullName} ($memberId) -> $canonicalRole',
            category: 'security',
            suspicious: true,
          );
          return {
            'success': false,
            'message': 'Only Chief Admin (SLPS) can assign or modify the Admin role.',
          };
        }

        final previousRole = Member.normalizeRole(
          targetMember.role,
          membershipType: targetMember.membershipType,
        );

        // Realtime write to Google Sheets before updating local state so button spinners reflect live processing
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.updateMemberRole(
            memberId: memberId,
            newRole: canonicalRole,
            adminId: activeActorId,
          );
          if (res['status'] == 'error') {
            return {
              'success': false,
              'message': res['message']?.toString() ?? 'Unable to update role.',
            };
          }
          remoteOk = res['status'] == 'success';
        } catch (_) {}

        _allMembers[idx] = _allMembers[idx].copyWith(role: canonicalRole);
        final prefs = await SharedPreferences.getInstance();
        if (_currentUser?.id == memberId) {
          _currentUser = _allMembers[idx];
          await prefs.setString(_sessionUserKey, jsonEncode(_currentUser!.toJson()));
        }
        await prefs.setString(
          _membersListKey,
          jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
        );
        await recordAuditLog(
          action: 'UPDATE_ROLE',
          actor: activeActorLabel,
          details:
              'Changed ${targetMember.fullName} ($memberId) role: $previousRole -> $canonicalRole',
          category: 'role',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
        notifyListeners();
        return {'success': true, 'role': canonicalRole};
      });

  bool _isRefreshingUserLive = false;
  Future<int>? _inFlightFullSync;
  DateTime? _lastFullSyncAt;

  /// Fast live check for the currently logged-in user (role, verification, profile).
  /// Runs without forcing a re-login and notifies all open screens immediately.
  Future<LiveUserRefreshResult> refreshCurrentUserLive() async {
    final user = _currentUser;
    if (user == null || _isRefreshingUserLive) {
      return const LiveUserRefreshResult();
    }
    final epoch = _sessionEpoch;
    _isRefreshingUserLive = true;
    try {
      final resp = await SheetApiService.instance.getMember(
        phone: user.phone.trim().isNotEmpty ? user.phone : null,
        qrCode: user.id.trim().isNotEmpty ? user.id : null,
      );
      if (epoch != _sessionEpoch) {
        return const LiveUserRefreshResult();
      }
      if (resp['status'] != 'success' || resp['member'] is! Map) {
        return const LiveUserRefreshResult();
      }
      final fresh = Member.fromJson(
        Map<String, dynamic>.from(resp['member'] as Map),
      );
      final oldRole = Member.normalizeRole(
        user.role,
        membershipType: user.membershipType,
      );
      final newRole = Member.normalizeRole(
        fresh.role,
        membershipType: fresh.membershipType,
      );
      final roleChanged = oldRole != newRole;
      final verificationChanged = user.verified != fresh.verified;
      final profileChanged =
          jsonEncode(user.toJson()) != jsonEncode(fresh.toJson());

      if (!roleChanged && !verificationChanged && !profileChanged) {
        return const LiveUserRefreshResult();
      }

      _currentUser = fresh;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_sessionUserKey, jsonEncode(fresh.toJson()));

      final idx = _allMembers.indexWhere((m) => m.id == fresh.id);
      if (idx != -1) {
        _allMembers[idx] = fresh;
      } else {
        _allMembers.insert(0, fresh);
      }
      await prefs.setString(
        _membersListKey,
        jsonEncode(_allMembers.map((m) => m.toJson()).toList()),
      );

      notifyListeners();

      if (roleChanged) {
        const rankMap = {
          'Member': 0,
          'Committee Member': 1,
          'Trustee': 2,
          'Admin': 3,
        };
        final oldRank = rankMap[oldRole] ?? 0;
        final newRank = rankMap[newRole] ?? 0;
        final verb = newRank > oldRank
            ? 'Promoted'
            : (newRank < oldRank ? 'Updated (Demoted)' : 'Updated');
        final title = 'Samaj Role $verb';
        final body = 'Your SLPS Vapi role has been updated from $oldRole to $newRole.';
        _notifications.insert(
          0,
          NotificationItem(
            id: 'ROLE_${DateTime.now().millisecondsSinceEpoch}',
            title: title,
            text: body,
            time: 'Just now',
            unread: true,
            targetTab: 'profile',
          ),
        );
        if (!FcmService.instance.wasRecentlyPushed('role_change')) {
          unawaited(
            FcmService.instance.showLocalNotification(
              id: 'role_${fresh.id}_$newRole'.hashCode,
              title: title,
              body: body,
              data: <String, dynamic>{
                'type': 'role_change',
                'role': newRole,
                'member_id': fresh.id,
              },
            ),
          );
        }
        notifyListeners();
        syncWithGoogleSheets().catchError((_) => _allMembers.length);
      }

      return LiveUserRefreshResult(
        changed: true,
        roleChanged: roleChanged,
        verificationChanged: verificationChanged,
        previousRole: oldRole,
        newRole: newRole,
        verified: fresh.verified,
      );
    } catch (_) {
      return const LiveUserRefreshResult();
    } finally {
      _isRefreshingUserLive = false;
    }
  }

  /// Coalesced background sync that avoids spamming Google Sheets on overlapping timers.
  Future<int> syncWithGoogleSheetsIfStale({
    Duration minInterval = const Duration(seconds: 20),
  }) {
    final existing = _inFlightFullSync;
    if (existing != null) return existing;
    final last = _lastFullSyncAt;
    if (last != null && DateTime.now().difference(last) < minInterval) {
      return Future.value(_allMembers.length);
    }
    return syncWithGoogleSheets();
  }

  /// Two-way synchronization with Google Sheets database
  Future<int> syncWithGoogleSheets() {
    final existing = _inFlightFullSync;
    if (existing != null) return existing;
    final future = _performFullSync();
    _inFlightFullSync = future;
    future.whenComplete(() {
      if (identical(_inFlightFullSync, future)) {
        _inFlightFullSync = null;
      }
    });
    return future;
  }

  Future<int> _performFullSync() async {
    final epoch = _sessionEpoch;
    try {
      final prefs = await SharedPreferences.getInstance();
      bool anyUpdated = false;

      final results = await Future.wait<dynamic>([
        SheetApiService.instance.getAllMembers().catchError((_) => <dynamic>[]),
        SheetApiService.instance.getEvents().catchError((_) => null),
        SheetApiService.instance.getNotices().catchError((_) => null),
        SheetApiService.instance.getBusinesses().catchError((_) => null),
        SheetApiService.instance.getJobs().catchError((_) => null),
        SheetApiService.instance.getMatrimonial().catchError((_) => null),
        SheetApiService.instance.getTrustees().catchError((_) => null),
        SheetApiService.instance.getAds().catchError((_) => null),
        syncFamilyMembersFromSheets(
          headMemberId: isUserAdmin ? null : _currentUser?.id,
          notify: false,
        ).catchError((_) => false),
        if (isChiefAdmin)
          syncAuditLogsFromSheets(notify: false).catchError((_) => false),
      ]);

      final sheetData = results[0] as List<dynamic>;
      if (sheetData.isNotEmpty) {
        final List<Member> remoteMembers = [];
        for (final item in sheetData) {
          try {
            if (item is Map<String, dynamic>) {
              remoteMembers.add(Member.fromJson(item));
            } else if (item is Map) {
              remoteMembers.add(Member.fromJson(Map<String, dynamic>.from(item)));
            }
          } catch (_) {}
        }

        if (remoteMembers.isNotEmpty) {
          _allMembers = remoteMembers;
          _invalidateDerivedCaches();
          if (epoch == _sessionEpoch && _currentUser != null) {
            final curPhone = _phoneLast10(_currentUser!.phone);
            final curIdx = _allMembers.indexWhere(
              (m) =>
                  m.id == _currentUser!.id ||
                  (curPhone.isNotEmpty && _phoneLast10(m.phone) == curPhone),
            );
            if (curIdx != -1) {
              _currentUser = _allMembers[curIdx];
              if (await _writeStringIfChanged(
                prefs,
                _sessionUserKey,
                jsonEncode(_currentUser!.toJson()),
              )) {
                anyUpdated = true;
              }
            }
          }
          if (!(prefs.getBool(_hasSyncedSheetsKey) ?? false)) {
            await prefs.setBool(_hasSyncedSheetsKey, true);
          }
          final membersJson = await _encodeJsonAsync(
            _allMembers.map((m) => m.toJson()).toList(),
          );
          if (await _writeStringIfChanged(
            prefs,
            _membersListKey,
            membersJson,
          )) {
            anyUpdated = true;
          }
        }
      }

      // Sync Events
      final remoteEvents = results[1] as List<dynamic>?;
      if (remoteEvents != null && remoteEvents.isNotEmpty) {
        final parsed = remoteEvents
            .whereType<Map>()
            .map((e) => EventItem.fromJson(Map<String, dynamic>.from(e)))
            .where((e) => e.id.isNotEmpty && e.title.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          // Preserve local attendance details if remote event doesn't carry full attendees yet
          final localMap = {for (final e in _events) e.id: e};
          _events = parsed.map((re) {
            final le = localMap[re.id];
            if (re.attendees.isEmpty && le != null && le.attendees.isNotEmpty) {
              return re.copyWith(attendees: le.attendees);
            }
            return re;
          }).toList();
          final eventsJson = await _encodeJsonAsync(
            _events.map((e) => e.toJson()).toList(),
          );
          if (await _writeStringIfChanged(
            prefs,
            _eventsKey,
            eventsJson,
          )) {
            anyUpdated = true;
          }
        }
      }

      // Sync Notices
      final remoteNotices = results[2] as List<dynamic>?;
      if (remoteNotices != null && remoteNotices.isNotEmpty) {
        final previousIds = _announcements.map((a) => a.id).toSet();
        final prefs = await SharedPreferences.getInstance();
        final firstSyncDone =
            prefs.getBool('slps_first_notice_sync_done') ?? false;
        final parsed = remoteNotices
            .whereType<Map>()
            .map((n) => AnnouncementItem.fromJson(Map<String, dynamic>.from(n)))
            .where((n) => n.id.isNotEmpty && n.title.isNotEmpty)
            .toList();
        if (parsed.isNotEmpty) {
          final List<AnnouncementItem> newlyArrived;
          if (!firstSyncDone) {
            await prefs.setBool('slps_first_notice_sync_done', true);
            // First-time user: only notify for pinned notices so older notices don't flood the phone
            newlyArrived = parsed.where((n) => n.pinned).toList();
          } else {
            newlyArrived = previousIds.isNotEmpty
                ? parsed.where((n) => !previousIds.contains(n.id)).toList()
                : parsed;
          }
          _announcements = parsed;
          if (await _saveAnnouncementsToPrefs()) {
            anyUpdated = true;
          }
          for (final n in newlyArrived) {
            final notifId = 'NOTIF_${n.id}';
            if (!_notifications.any((x) => x.id == notifId)) {
              _notifications.insert(
                0,
                NotificationItem(
                  id: notifId,
                  title: n.title,
                  text: n.description,
                  time: 'Just now',
                  unread: true,
                  targetTab: 'announcements',
                ),
              );
              anyUpdated = true;
              FcmService.instance.showLocalNotification(
                id: n.id.hashCode,
                title: n.title,
                body: n.description.isNotEmpty
                    ? n.description
                    : 'New notice published on the Notice Board.',
                data: {'type': 'notice', 'route': 'notices', 'notice_id': n.id},
              );
            }
          }
        }
      }

      // Sync Businesses
      final remoteBiz = results[3] as List<dynamic>?;
      if (remoteBiz != null) {
        _businesses = remoteBiz
            .whereType<Map>()
            .map((b) => BusinessItem.fromJson(Map<String, dynamic>.from(b)))
            .where((b) => b.id.isNotEmpty && b.name.isNotEmpty)
            .toList();
        final bizJson = await _encodeJsonAsync(
          _businesses.map((e) => e.toJson()).toList(),
        );
        if (await _writeStringIfChanged(
          prefs,
          _businessesKey,
          bizJson,
        )) {
          anyUpdated = true;
        }
      }

      // Sync Jobs
      final remoteJobs = results[4] as List<dynamic>?;
      if (remoteJobs != null) {
        _jobs = remoteJobs
            .whereType<Map>()
            .map((j) => JobProfile.fromJson(Map<String, dynamic>.from(j)))
            .where((j) => j.id.isNotEmpty && j.name.isNotEmpty)
            .toList();
        final jobsJson = await _encodeJsonAsync(
          _jobs.map((e) => e.toJson()).toList(),
        );
        if (await _writeStringIfChanged(
          prefs,
          _jobsKey,
          jobsJson,
        )) {
          anyUpdated = true;
        }
      }

      // Sync Matrimonial
      final remoteMat = results[5] as List<dynamic>?;
      if (remoteMat != null) {
        _matrimonialProfiles = remoteMat
            .whereType<Map>()
            .map((m) => MatrimonialProfile.fromJson(Map<String, dynamic>.from(m)))
            .where((m) => m.id.isNotEmpty && m.name.isNotEmpty)
            .toList();
        final matJson = await _encodeJsonAsync(
          _matrimonialProfiles.map((e) => e.toJson()).toList(),
        );
        if (await _writeStringIfChanged(
          prefs,
          _matrimonialKey,
          matJson,
        )) {
          anyUpdated = true;
        }
      }

      // Sync Trustees
      final remoteTrustees = results[6] as List<dynamic>?;
      if (remoteTrustees != null && remoteTrustees.isNotEmpty) {
        final mergedById = <String, TrusteeMember>{
          for (final seed in _defaultSeededTrustees()) seed.resolvedId: seed,
        };
        final removedIds = Set<String>.from(_removedTrusteeIds);

        for (final item in remoteTrustees.whereType<Map>()) {
          final t = TrusteeMember.fromJson(Map<String, dynamic>.from(item));
          if (t.resolvedId.isEmpty) continue;
          if (t.designation == '__REMOVED__' || t.name == '__REMOVED__') {
            removedIds.add(t.resolvedId);
            mergedById.remove(t.resolvedId);
            continue;
          }
          if (t.name.isEmpty) continue;
          removedIds.remove(t.resolvedId);
          mergedById[t.resolvedId] = t;
        }

        _removedTrusteeIds = removedIds;
        _trustees = mergedById.values
            .where((t) => !_removedTrusteeIds.contains(t.resolvedId))
            .toList();
        _invalidateDerivedCaches();
        if (await _saveTrusteesToPrefs(prefs)) {
          anyUpdated = true;
        }
      }

      if (results[7] == true) {
        anyUpdated = true;
      }
      if (results.length > 8 && results[8] == true) {
        anyUpdated = true;
      }

      // Sync Family & Audit Logs (shifted indices due to getAds at index 7)
      // Sync Ads
      final remoteAds = results[7] as List<dynamic>?;
      if (remoteAds != null) {
        final parsedAds = remoteAds
            .whereType<Map>()
            .map((e) => AdItem.fromJson(Map<String, dynamic>.from(e)))
            .where((a) => a.id.isNotEmpty && a.mediaUrl.isNotEmpty)
            .toList();
        _ads
          ..clear()
          ..addAll(parsedAds);
        final adsJson = await _encodeJsonAsync(
          _ads.map((e) => e.toJson()).toList(),
        );
        if (await _writeStringIfChanged(prefs, _adsKey, adsJson)) {
          anyUpdated = true;
        }
      }

      _lastFullSyncAt = DateTime.now();

      if (anyUpdated) {
        notifyListeners();
      }
      return _allMembers.length;
    } catch (_) {}
    return _allMembers.length;
  }

  // ==========================================
  // EVENT & ATTENDANCE MANAGEMENT (Admin & Committee)
  // ==========================================

  Future<void> adminCreateEvent(
    EventItem event, {
    bool? postToFacebook,
    bool? postToInstagram,
  }) =>
      ProcessingController.run(() async {
        _events.insert(0, event);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _eventsKey,
          jsonEncode(_events.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.createEvent(
            eventId: event.id,
            title: event.title,
            date: event.date,
            time: event.startTime,
            location: event.venue,
            description: event.description,
            status: event.status,
            createdBy: _currentUser?.fullName ?? activeActorId,
            postToFacebook: postToFacebook,
            postToInstagram: postToInstagram,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'CREATE_EVENT',
          actor: activeActorLabel,
          details: 'Created event "${event.title}" (${event.date})',
          category: 'event',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Future<void> adminUpdateEvent(EventItem event) =>
      ProcessingController.run(() async {
        final idx = _events.indexWhere((e) => e.id == event.id);
        if (idx != -1) {
          _events[idx] = event;
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            _eventsKey,
            jsonEncode(_events.map((e) => e.toJson()).toList()),
          );
          notifyListeners();
          bool remoteOk = false;
          try {
            final res = await SheetApiService.instance.updateEvent(
              eventId: event.id,
              title: event.title,
              date: event.date,
              time: event.startTime,
              location: event.venue,
              description: event.description,
              status: event.status,
              adminId: activeActorId,
            );
            remoteOk = res['status'] == 'success';
          } catch (_) {}
          await recordAuditLog(
            action: 'UPDATE_EVENT',
            actor: activeActorLabel,
            details: 'Updated event "${event.title}" (${event.id})',
            category: 'event',
            suspicious: false,
            backendAlreadyLogs: remoteOk,
          );
        }
      });

  Future<void> adminDeleteEvent(String eventId) =>
      ProcessingController.run(() async {
        final existing = _events.where((e) => e.id == eventId).toList();
        final label =
            existing.isNotEmpty ? '"${existing.first.title}" ($eventId)' : eventId;
        _events.removeWhere((e) => e.id == eventId);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _eventsKey,
          jsonEncode(_events.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.deleteEvent(
            eventId: eventId,
            adminId: activeActorId,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}
        await recordAuditLog(
          action: 'DELETE_EVENT',
          actor: activeActorLabel,
          details: 'Deleted event $label',
          category: 'event',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });

  Member? _findMemberById(String memberId) {
    final trimmed = memberId.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    for (final m in _allMembers) {
      if (m.id.toLowerCase() == lower) return m;
    }
    if (_currentUser != null && _currentUser!.id.toLowerCase() == lower) {
      return _currentUser;
    }

    // Support short trailing member numbers (e.g., "1001", "1002", "1003")
    if (RegExp(r'^\d{3,6}$').hasMatch(lower)) {
      for (final m in _allMembers) {
        final mid = m.id.trim().toLowerCase();
        if (mid.endsWith('-$lower') || mid == lower) return m;
      }
      if (_currentUser != null) {
        final cid = _currentUser!.id.trim().toLowerCase();
        if (cid.endsWith('-$lower') || cid == lower) return _currentUser;
      }
    }
    return null;
  }

  /// Resolves either a Samaj member QR (`SLPS-MEMBER:...` / `SLPS-YYYY-NNNN`)
  /// or a family member QR (`SLPS-FAMILY:{...}` / `SLPS-FAM-...` / `FAM-...`).
  DecodedQrIdentity? resolveQrIdentity(String qrData) {
    final cleanPayload = qrData.trim();
    if (cleanPayload.isEmpty) return null;

    // 1. Self-contained Family Member QR payload
    final parsedFamily = FamilyMember.tryParseQrPayload(cleanPayload);
    if (parsedFamily != null) {
      final head = _findMemberById(parsedFamily.headMemberId);
      return DecodedQrIdentity.family(parsedFamily, headMember: head);
    }

    // 2. Local Family Member lookup by ID (S1528A or SLPS-FAM-...) or name
    final famMatch =
        RegExp(r'S\d+[A-Za-z]+|(?:SLPS-)?FAM-\d+', caseSensitive: false)
            .firstMatch(cleanPayload);
    final famTargetId = famMatch?.group(0) ?? cleanPayload;
    for (final f in _familyMembers) {
      if (f.id.toLowerCase() == famTargetId.toLowerCase() ||
          cleanPayload.toLowerCase().contains(f.id.toLowerCase())) {
        final head = _findMemberById(f.headMemberId) ?? _currentUser;
        return DecodedQrIdentity.family(f, headMember: head);
      }
    }

    // 3. Samaj Member QR / ID lookup
    String targetId = cleanPayload;
    if (cleanPayload.startsWith('SLPS-MEMBER:')) {
      final parts = cleanPayload.split(':');
      if (parts.length > 1) {
        targetId = parts[1].trim();
      }
    } else {
      final qrMatch = RegExp(r'QR_SLPS_(\d+)', caseSensitive: false)
          .firstMatch(cleanPayload);
      if (qrMatch != null) {
        targetId = 'SLPS${qrMatch.group(1)!}';
      } else {
        final match = RegExp(r'SLPS-\d{4}-\d+|SLPS\d+', caseSensitive: false)
            .firstMatch(cleanPayload);
        if (match != null) {
          targetId = match.group(0)!.toUpperCase();
        }
      }
    }

    final exactMember = _findMemberById(targetId);
    if (exactMember != null) {
      return DecodedQrIdentity.member(exactMember);
    }

    final lowerPayload = cleanPayload.toLowerCase();
    final memberIdx = _allMembers.indexWhere(
      (m) =>
          lowerPayload.contains(m.id.toLowerCase()) ||
          lowerPayload.contains(m.fullName.toLowerCase()),
    );
    if (memberIdx != -1) {
      return DecodedQrIdentity.member(_allMembers[memberIdx]);
    }

    return null;
  }

  /// Fast single-event attendance sync for multi-phone live scanner screens.
  Future<void> syncSingleEventAttendance(String eventId) async {
    try {
      final resp = await SheetApiService.instance.getEventAttendance(eventId);
      if (resp['status'] != 'success' || resp['data'] is! List) return;
      final list = resp['data'] as List;
      final parsed = list
          .whereType<Map>()
          .map((a) => AttendanceRecord.fromJson(Map<String, dynamic>.from(a)))
          .toList();
      final idx = _events.indexWhere((e) => e.id == eventId);
      if (idx == -1) return;
      if (parsed.length != _events[idx].attendees.length) {
        _events[idx] = _events[idx].copyWith(attendees: parsed);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _eventsKey,
          jsonEncode(_events.map((e) => e.toJson()).toList()),
        );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>> markEventAttendance({
    required String eventId,
    required String qrData,
    required String markedByName,
    required String markedByRole,
  }) async {
        final cleanPayload = qrData.trim();
        final identity = resolveQrIdentity(cleanPayload);

        if (identity == null) {
          await recordAuditLog(
            action: 'QR_SCAN_INVALID',
            actor: '$markedByName ($activeActorId)',
            details:
                'Scanned unrecognized QR "$cleanPayload" at event $eventId',
            category: 'security',
            suspicious: true,
          );
          return {
            'success': false,
            'error':
                'Unrecognized QR code or profile not found in Samaj Directory ($cleanPayload)',
          };
        }

        final eventIdx = _events.indexWhere((e) => e.id == eventId);
        if (eventIdx == -1) {
          return {
            'success': false,
            'error': 'Selected event not found or inactive.',
          };
        }

        final event = _events[eventIdx];
        final st = event.status.trim().toLowerCase();
        if (st == 'upcoming' || st == 'completed') {
          return {
            'success': false,
            'error':
                'Scanner is locked because this event is ${event.status}.',
          };
        }
        final attendeeId = identity.id;

        final alreadyMarked =
            event.attendees.any((a) => a.memberId == attendeeId);
        if (alreadyMarked) {
          await recordAuditLog(
            action: 'QR_SCAN_DUPLICATE',
            actor: '$markedByName ($activeActorId)',
            details:
                'Duplicate scan for ${identity.fullName} ($attendeeId) on ${event.title}',
            category: 'scan',
            suspicious: false,
          );
          return {
            'success': false,
            'alreadyMarked': true,
            'isFamilyMember': identity.isFamilyMember,
            'member': identity.member,
            'familyMember': identity.familyMember,
            'identity': identity,
            'error': '${identity.fullName} is already checked in for this event.',
          };
        }

        final now = DateTime.now();
        final hour = now.hour > 12 ? now.hour - 12 : (now.hour == 0 ? 12 : now.hour);
        final period = now.hour >= 12 ? 'PM' : 'AM';
        final minute = now.minute.toString().padLeft(2, '0');
        final timeStr = '$hour:$minute $period';

        final displayName = identity.isFamilyMember
            ? '${identity.fullName} (${identity.familyMember!.relation})'
            : identity.fullName;

        final record = AttendanceRecord(
          id: 'ATT-${DateTime.now().millisecondsSinceEpoch}',
          eventId: eventId,
          memberId: attendeeId,
          memberName: displayName,
          memberPhone: identity.phone,
          memberVillage: identity.nativePlace,
          checkInTime: timeStr,
          markedByName: markedByName,
          markedByRole: markedByRole,
        );

        final updatedAttendees = List<AttendanceRecord>.from(event.attendees)..add(record);
        _events[eventIdx] = event.copyWith(attendees: updatedAttendees);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _eventsKey,
          jsonEncode(_events.map((e) => e.toJson()).toList()),
        );
        notifyListeners();

        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.markAttendance(
            eventId: eventId,
            qrCodeOrMemberId: attendeeId,
            scannedById: activeActorId,
            scannedByName: markedByName,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}

        await recordAuditLog(
          action: 'QR_SCAN_ATTENDANCE',
          actor: '$markedByName ($activeActorId)',
          details:
              'Checked in $displayName ($attendeeId) for ${event.title}',
          category: 'scan',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );

        return {
          'success': true,
          'isFamilyMember': identity.isFamilyMember,
          'member': identity.member,
          'familyMember': identity.familyMember,
          'identity': identity,
          'record': record,
        };
  }

  // ==========================================
  // BOARD OF TRUSTEES MANAGEMENT (Chief Admin & Admin)
  // ==========================================

  Future<void> adminUpdateCommitteeDesignation(
    CommitteeMember member,
    String designation,
  ) =>
      ProcessingController.run(() async {
        if (!isUserAdmin) return;
        final nextDesig = designation.trim().isNotEmpty
            ? designation.trim()
            : 'Committee Member';
        final key = _committeeDesignationKeyFor(member.memberId, member.name);
        if (key.isEmpty) return;

        _committeeDesignations[key] = nextDesig;
        final prefs = await SharedPreferences.getInstance();
        await _writeStringIfChanged(
          prefs,
          _committeeDesignationsKey,
          jsonEncode(_committeeDesignations),
        );
        _cachedCommittee = null;
        notifyListeners();

        await recordAuditLog(
          action: 'UPDATE_COMMITTEE_DESIGNATION',
          actor: activeActorLabel,
          details:
              'Updated committee designation for "${member.name}" to "$nextDesig"',
          category: 'committee',
          suspicious: false,
        );
      });

  Future<TrusteeMember> adminAddOrUpdateTrustee(TrusteeMember trustee) =>
      ProcessingController.run(() async {
        final resolved = trustee.id.trim().isNotEmpty
            ? trustee
            : trustee.copyWith(
                id: 'TR-${DateTime.now().millisecondsSinceEpoch}',
              );
        final rid = resolved.resolvedId;
        _removedTrusteeIds.remove(rid);

        final idx = _trustees.indexWhere((t) =>
            t.resolvedId == rid ||
            (resolved.memberId.trim().isNotEmpty &&
                t.memberId.trim() == resolved.memberId.trim()) ||
            (trustee.id.trim().isEmpty &&
                _normalizePersonKey(t.name) ==
                    _normalizePersonKey(resolved.name)));
        if (idx != -1) {
          _trustees[idx] = resolved;
        } else {
          _trustees.insert(0, resolved);
        }

        await _saveTrusteesToPrefs();
        notifyListeners();

        final actor = _isAdminSession ? 'slps-admin-01' : activeActorId;
        bool remoteOk = false;
        try {
          final res = await SheetApiService.instance.upsertTrustee(
            resolved.toJson(),
            adminId: actor,
          );
          remoteOk = res['status'] == 'success';
        } catch (_) {}

        await recordAuditLog(
          action: 'UPSERT_TRUSTEE',
          actor: activeActorLabel,
          details: 'Saved trustee "${resolved.name}" (${resolved.designation})',
          category: 'trustee',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );

        return resolved;
      });

  Future<void> adminRemoveTrustee(TrusteeMember trustee) =>
      ProcessingController.run(() async {
        final rid = trustee.resolvedId;
        final normName = _normalizePersonKey(trustee.name);
        final normPhone = _phoneLast10(trustee.phone);

        final existedInExplicit = _trustees.any(
          (t) =>
              t.resolvedId == rid ||
              (trustee.memberId.isNotEmpty && t.memberId == trustee.memberId) ||
              (normName.isNotEmpty && _normalizePersonKey(t.name) == normName),
        );

        _trustees.removeWhere(
          (t) =>
              t.resolvedId == rid ||
              (trustee.memberId.isNotEmpty && t.memberId == trustee.memberId) ||
              (normName.isNotEmpty && _normalizePersonKey(t.name) == normName),
        );

        final isSeeded = rid.startsWith('SEED-TR-');
        if (isSeeded) {
          _removedTrusteeIds.add(rid);
        }

        // If backed by a dynamic member with the Trustee role, demote back to Member
        final linkedMembers = _allMembers.where((m) {
          if (!m.isTrusteeRole) return false;
          if (trustee.memberId.isNotEmpty && m.id == trustee.memberId) return true;
          if (normPhone.isNotEmpty && _phoneLast10(m.phone) == normPhone) return true;
          return normName.isNotEmpty && _normalizePersonKey(m.fullName) == normName;
        }).toList();

        for (final m in linkedMembers) {
          final updatedMembership = m.membershipType.toLowerCase().contains('trustee')
              ? 'Active Life Member'
              : m.membershipType;
          await adminUpdateMember(
            m.copyWith(
              role: 'Member',
              membershipType: updatedMembership,
            ),
          );
        }

        await _saveTrusteesToPrefs();
        notifyListeners();

        final actor = _isAdminSession ? 'slps-admin-01' : activeActorId;
        bool remoteOk = false;
        try {
          if (isSeeded) {
            final res = await SheetApiService.instance.upsertTrustee(
              {
                'id': rid,
                'name': '__REMOVED__',
                'designation': '__REMOVED__',
              },
              adminId: actor,
            );
            remoteOk = res['status'] == 'success';
          } else if (existedInExplicit && !rid.startsWith('MBR-')) {
            final res = await SheetApiService.instance.deleteTrusteeRemote(
              rid,
              adminId: actor,
            );
            remoteOk = res['status'] == 'success';
          }
        } catch (_) {}

        await recordAuditLog(
          action: 'DELETE_TRUSTEE',
          actor: activeActorLabel,
          details: 'Removed trustee "${trustee.name}" ($rid)',
          category: 'trustee',
          suspicious: false,
          backendAlreadyLogs: remoteOk,
        );
      });
}
