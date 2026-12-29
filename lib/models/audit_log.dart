class AuditLogEntry {
  final String id;
  final String action;
  final String actor;
  final String details;
  final String timestamp;
  final String isoTimestamp;
  final String category;
  final bool suspicious;
  final bool synced;

  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.actor,
    required this.details,
    required this.timestamp,
    required this.isoTimestamp,
    required this.category,
    this.suspicious = false,
    this.synced = true,
  });

  DateTime get sortDate {
    final parsedIso = DateTime.tryParse(isoTimestamp.trim());
    if (parsedIso != null) return parsedIso.toUtc();
    final parsedTs = DateTime.tryParse(timestamp.trim());
    if (parsedTs != null) return parsedTs.toUtc();
    final m = RegExp(r'(\d{10,13})').firstMatch(id);
    if (m != null) {
      final ms = int.tryParse(m.group(1)!);
      if (ms != null) {
        return DateTime.fromMillisecondsSinceEpoch(
          ms < 100000000000 ? ms * 1000 : ms,
          isUtc: true,
        );
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }

  String get displayTime {
    final parsedIso = DateTime.tryParse(isoTimestamp.trim());
    if (parsedIso != null) {
      return formatTimestamp(parsedIso.toLocal());
    }
    if (timestamp.trim().isNotEmpty) return timestamp.trim();
    return '';
  }

  static String formatTimestamp(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = dt.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final mon = months[local.month - 1];
    final year = local.year;
    final h24 = local.hour;
    final h12 = h24 > 12 ? h24 - 12 : (h24 == 0 ? 12 : h24);
    final hh = h12.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    final ampm = h24 >= 12 ? 'PM' : 'AM';
    return '$day $mon $year, $hh:$mm:$ss $ampm';
  }

  static String inferCategory(String action) {
    final a = action.trim().toUpperCase();
    if (a.contains('SUSPICIOUS') ||
        a.contains('UNAUTHORIZED') ||
        a.contains('LOCKED') ||
        a.contains('DENIED') ||
        a.contains('BLOCKED') ||
        a.contains('TAMPER') ||
        a.contains('FAILED')) {
      return 'security';
    }
    if (a.contains('LOGIN') ||
        a.contains('LOGOUT') ||
        a.contains('OTP') ||
        a.contains('PASSWORD')) {
      return 'auth';
    }
    if (a.contains('ROLE') || a.contains('VERIFICATION')) {
      return 'role';
    }
    if (a.contains('SELF_PROFILE') || a.contains('PROFILE')) {
      return 'profile';
    }
    if (a.contains('FAMILY')) {
      return 'family';
    }
    if (a.contains('MEMBER')) {
      return 'member';
    }
    if (a.contains('SCAN') || a.contains('ATTENDANCE')) {
      return 'scan';
    }
    if (a.contains('EVENT')) {
      return 'event';
    }
    if (a.contains('NOTICE')) {
      return 'notice';
    }
    if (a.contains('BUSINESS') ||
        a.contains('JOB') ||
        a.contains('MATRIMONIAL')) {
      return 'ecosystem';
    }
    if (a.contains('TRUSTEE')) {
      return 'trustee';
    }
    if (a.contains('CHIEF_ADMIN_CREDS') || a.contains('SETTINGS')) {
      return 'settings';
    }
    return 'system';
  }

  static bool inferSuspicious(String action, String details) {
    final a = action.trim().toUpperCase();
    final d = details.trim().toUpperCase();
    const suspiciousKeywords = [
      'SUSPICIOUS',
      'UNAUTHORIZED',
      'CHIEF_ADMIN_ONLY',
      'ADMIN_ONLY',
      'LOCKED',
      'MAX_ATTEMPTS',
      'BLOCKED',
      'TAMPER',
      'INVALID_QR',
      'QR_SCAN_INVALID',
      'UNRECOGNIZED QR',
      'CHIEF_ADMIN_LOGIN_FAILED',
      'CHIEF_ADMIN_CREDS_FAILED',
      'CHIEF_ADMIN_OTP_BLOCKED',
      'FAILED_LOGIN_SUSPICIOUS',
      'PERMISSION_DENIED',
    ];
    for (final kw in suspiciousKeywords) {
      if (a.contains(kw) || d.contains(kw)) return true;
    }
    if (a.contains('LOGIN_FAILED') ||
        a.contains('OTP_VERIFY_FAILED') ||
        a.contains('OTP_SEND_FAILED')) {
      return true;
    }
    return false;
  }

  static String shortLabelForAction(String action) {
    final a = action.trim().toUpperCase();
    switch (a) {
      case 'CHIEF_ADMIN_LOGIN':
        return 'Chief Admin Login';
      case 'CHIEF_ADMIN_LOGIN_FAILED':
        return 'Failed Chief Admin Login';
      case 'CHIEF_ADMIN_OTP_BLOCKED':
        return 'Blocked Chief Admin OTP';
      case 'CHIEF_ADMIN_CREDS_UPDATED':
        return 'Chief Admin Credentials Updated';
      case 'CHIEF_ADMIN_CREDS_FAILED':
        return 'Failed Credentials Change';
      case 'PASSWORD_LOGIN':
        return 'Password Login';
      case 'LOGIN_FAILED':
        return 'Failed Password Login';
      case 'PASSWORD_LOCKED':
        return 'Account Password Locked';
      case 'OTP_SENT':
        return 'OTP Sent';
      case 'OTP_LOGIN_VERIFIED':
        return 'OTP Login';
      case 'OTP_REGISTER_VERIFIED':
        return 'Registration OTP Verified';
      case 'OTP_VERIFY_FAILED':
        return 'Failed OTP Attempt';
      case 'LOGOUT':
        return 'Signed Out';
      case 'CHANGE_PASSWORD':
        return 'Password Changed';
      case 'RESET_PASSWORD':
        return 'Password Reset';
      case 'REGISTER_MEMBER':
        return 'Member Registered';
      case 'UPDATE_SELF_PROFILE':
        return 'Profile Edited';
      case 'UPDATE_MEMBER':
        return 'Member Data Updated';
      case 'DELETE_MEMBER':
        return 'Member Deleted';
      case 'UPDATE_VERIFICATION':
        return 'Verification Updated';
      case 'UPDATE_ROLE':
        return 'Role Changed';
      case 'QR_SCAN_ATTENDANCE':
        return 'QR Scan Check-In';
      case 'QR_SCAN_DUPLICATE':
        return 'Duplicate QR Scan';
      case 'QR_SCAN_INVALID':
        return 'Invalid QR Scan';
      case 'CREATE_EVENT':
        return 'Event Created';
      case 'UPDATE_EVENT':
        return 'Event Updated';
      case 'DELETE_EVENT':
        return 'Event Deleted';
      case 'PUBLISH_NOTICE':
        return 'Notice Published';
      case 'UPDATE_NOTICE':
        return 'Notice Updated';
      case 'DELETE_NOTICE':
        return 'Notice Deleted';
      case 'ADD_FAMILY_MEMBER':
      case 'UPSERT_FAMILY_MEMBER':
        return 'Family Member Saved';
      case 'UPDATE_FAMILY_MEMBER':
        return 'Family Member Updated';
      case 'DELETE_FAMILY_MEMBER':
        return 'Family Member Deleted';
      case 'ADD_BUSINESS':
      case 'UPSERT_BUSINESS':
        return 'Business Saved';
      case 'UPDATE_BUSINESS':
        return 'Business Updated';
      case 'DELETE_BUSINESS':
        return 'Business Deleted';
      case 'ADD_JOB':
      case 'UPSERT_JOB':
        return 'Job Profile Saved';
      case 'UPDATE_JOB':
        return 'Job Profile Updated';
      case 'DELETE_JOB':
        return 'Job Profile Deleted';
      case 'ADD_MATRIMONIAL':
      case 'UPSERT_MATRIMONIAL':
        return 'Matrimonial Saved';
      case 'UPDATE_MATRIMONIAL':
        return 'Matrimonial Updated';
      case 'DELETE_MATRIMONIAL':
        return 'Matrimonial Deleted';
      case 'UPSERT_TRUSTEE':
        return 'Trustee Saved';
      case 'DELETE_TRUSTEE':
        return 'Trustee Removed';
      case 'UNAUTHORIZED_ACTION':
      case 'UNAUTHORIZED_AUDIT_ACCESS':
        return 'Unauthorized Attempt';
      default:
        return action
            .replaceAll('_', ' ')
            .toLowerCase()
            .split(' ')
            .where((w) => w.isNotEmpty)
            .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
            .join(' ');
    }
  }

  Map<String, dynamic> toJson() => {
        'log_id': id,
        'action': action,
        'performed_by': actor,
        'details': details,
        'timestamp': timestamp,
        'iso_timestamp': isoTimestamp,
        'category': category,
        'suspicious': suspicious,
        'synced': synced,
      };

  AuditLogEntry copyWith({
    String? id,
    String? action,
    String? actor,
    String? details,
    String? timestamp,
    String? isoTimestamp,
    String? category,
    bool? suspicious,
    bool? synced,
  }) =>
      AuditLogEntry(
        id: id ?? this.id,
        action: action ?? this.action,
        actor: actor ?? this.actor,
        details: details ?? this.details,
        timestamp: timestamp ?? this.timestamp,
        isoTimestamp: isoTimestamp ?? this.isoTimestamp,
        category: category ?? this.category,
        suspicious: suspicious ?? this.suspicious,
        synced: synced ?? this.synced,
      );

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    final action = (json['action'] ?? 'SYSTEM_EVENT').toString().trim();
    final details = (json['details'] ?? '').toString().trim();
    final rawSuspicious = json['suspicious'];
    final explicitSuspicious = rawSuspicious == true ||
        rawSuspicious?.toString().trim().toLowerCase() == 'true';
    final rawCat = (json['category'] ?? '').toString().trim().toLowerCase();
    final category = rawCat.isNotEmpty ? rawCat : inferCategory(action);
    final suspicious = explicitSuspicious || inferSuspicious(action, details);
    final iso = (json['iso_timestamp'] ?? json['isoTimestamp'] ?? '')
        .toString()
        .trim();
    final ts = (json['timestamp'] ?? '').toString().trim();

    return AuditLogEntry(
      id: (json['log_id'] ?? json['id'] ?? '').toString().trim(),
      action: action,
      actor: (json['performed_by'] ?? json['actor'] ?? 'System')
          .toString()
          .trim(),
      details: details,
      timestamp: ts,
      isoTimestamp: iso,
      category: category,
      suspicious: suspicious,
      synced: json['synced'] == null
          ? true
          : (json['synced'] == true || json['synced']?.toString() == 'true'),
    );
  }
}
