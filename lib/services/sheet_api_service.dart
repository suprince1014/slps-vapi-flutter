import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Service to interact with the Google Sheets & Apps Script Web App API.
class SheetApiService {
  static final SheetApiService instance = SheetApiService._internal();
  SheetApiService._internal();

  /// Backend API URL (Hostinger PHP+MySQL).
  /// Override at build time with:
  ///   flutter build apk --dart-define=SLPS_API_URL=https://yourdomain.com/slps_api/api.php
  static const String _defaultHostingerUrl =
      'https://supple-lawngreen-wombat-02.hostingersite.com/slps_api/api.php';

  static String webAppUrl = const String.fromEnvironment(
    'SLPS_API_URL',
    defaultValue: _defaultHostingerUrl,
  );

  @visibleForTesting
  static http.Client? httpClientOverride;

  static final http.Client _sharedClient = http.Client();

  Future<http.Response> _doPost(
    Uri uri, {
    Map<String, String>? headers,
    Object? body,
  }) {
    final client = httpClientOverride ?? _sharedClient;
    return client.post(uri, headers: headers, body: body);
  }

  Future<http.Response> _doGet(Uri uri) {
    final client = httpClientOverride ?? _sharedClient;
    return client.get(uri);
  }

  /// Generic POST request helper with Google Apps Script 302 redirect following.
  ///
  /// Uses `text/plain; charset=utf-8` so Flutter Web browsers treat it as a
  /// CORS simple request (avoiding an `OPTIONS` preflight that Google Apps
  /// Script does not answer with CORS headers). Apps Script `doPost` parses
  /// `e.postData.contents` as JSON regardless of the Content-Type header.
  Future<Map<String, dynamic>> _post(Map<String, dynamic> body) async {
    try {
      final baseUri = Uri.parse(webAppUrl);
      final response = await _doPost(
        baseUri,
        headers: {'Content-Type': 'text/plain; charset=utf-8'},
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 25));

      http.Response finalResponse = response;
      if (response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303 ||
          response.statusCode == 307 ||
          response.statusCode == 308) {
        final location = response.headers['location'];
        if (location != null && location.isNotEmpty) {
          finalResponse = await _doGet(baseUri.resolve(location))
              .timeout(const Duration(seconds: 25));
        }
      }

      if (finalResponse.statusCode == 200) {
        final decoded = jsonDecode(finalResponse.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {
          'status': 'error',
          'message': 'Unexpected server response format.',
        };
      } else {
        return {
          'status': 'error',
          'message':
              'Server error (${finalResponse.statusCode}): ${finalResponse.reasonPhrase ?? 'Request failed'}',
        };
      }
    } catch (e) {
      debugPrint('SheetApiService Error: $e');
      return {
        'status': 'error',
        'message': 'Network error. Please check your internet connection and try again.',
      };
    }
  }

  /// Send 6-digit OTP via Google Apps Script -> StartMessaging SMS API
  Future<Map<String, dynamic>> sendOtp({
    required String phone10,
    String purpose = 'login',
  }) async {
    return await _post({
      'action': 'sendOtp',
      'phone': phone10,
      'purpose': purpose,
    });
  }

  /// Verify 6-digit OTP via Google Apps Script
  Future<Map<String, dynamic>> verifyOtp({
    required String phone10,
    required String otp,
    String purpose = 'login',
  }) async {
    return await _post({
      'action': 'verifyOtp',
      'phone': phone10,
      'otp': otp,
      'purpose': purpose,
    });
  }

  /// Sign in with 10-digit mobile number and account password
  Future<Map<String, dynamic>> loginWithPassword({
    required String phone10,
    required String password,
  }) async {
    return await _post({
      'action': 'loginWithPassword',
      'phone': phone10,
      'password': password,
    });
  }

  /// Sign in as a Family Member using Family ID (e.g. S1528A) and Family Head's DOB
  Future<Map<String, dynamic>> loginFamilyMember({
    required String familyId,
    required String password,
  }) async {
    return await _post({
      'action': 'loginFamilyMember',
      'family_id': familyId.trim().toUpperCase(),
      'password': password,
    });
  }

  /// Change member password (verifies current password on Google Sheets)
  Future<Map<String, dynamic>> changePassword({
    required String phone,
    required String memberId,
    required String currentPassword,
    required String newPassword,
  }) async {
    return await _post({
      'action': 'changePassword',
      'phone': phone,
      'member_id': memberId,
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }

  /// Reset a member's password back to default (DOB in ddmmyyyy format) or set a custom password (Chief Admin)
  Future<Map<String, dynamic>> resetMemberPassword({
    required String memberId,
    String phone = '',
    String adminId = 'Admin',
    String newPassword = '',
  }) async {
    return await _post({
      'action': 'resetMemberPassword',
      'member_id': memberId,
      'phone': phone,
      'admin_id': adminId,
      if (newPassword.isNotEmpty) 'new_password': newPassword,
    });
  }

  /// 1. Fetch Member by Phone or QR Code
  Future<Map<String, dynamic>> getMember({
    String? phone,
    String? qrCode,
  }) async {
    final Map<String, dynamic> body = {'action': 'getMember'};
    if (phone != null) body['phone'] = phone;
    if (qrCode != null) body['qr_code'] = qrCode;
    return await _post(body);
  }

  /// 2. Fetch all members (for Admin Directory)
  Future<List<dynamic>> getAllMembers() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getMembers'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching members from sheet: $e');
    }
    return [];
  }

  /// Fetch family members from Google Sheets (optionally filtered by headMemberId).
  /// Returns `null` when offline or when the backend action is unavailable.
  Future<List<dynamic>?> getFamilyMembers({String? headMemberId}) async {
    try {
      final uri = (headMemberId != null && headMemberId.trim().isNotEmpty)
          ? Uri.parse(
              '$webAppUrl?action=getFamilyMembers&head_member_id=${Uri.encodeQueryComponent(headMemberId.trim())}',
            )
          : Uri.parse('$webAppUrl?action=getFamilyMembers');
      final response = await _doGet(uri).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching family members from sheet: $e');
    }
    return null;
  }

  /// Create or update a family member in the Google Sheets Family_Members table.
  Future<Map<String, dynamic>> upsertFamilyMember(
    Map<String, dynamic> familyJson,
  ) async {
    return await _post({'action': 'upsertFamilyMember', ...familyJson});
  }

  /// Delete a family member from the Google Sheets Family_Members table.
  Future<Map<String, dynamic>> deleteFamilyMemberRemote({
    required String familyId,
    String headMemberId = '',
  }) async {
    return await _post({
      'action': 'deleteFamilyMember',
      'id': familyId,
      'head_member_id': headMemberId,
    });
  }

  /// Register or add a member to Google Sheets
  Future<Map<String, dynamic>> registerMember({
    required String firstName,
    String middleName = '',
    required String lastName,
    required String phone,
    String email = '',
    String role = 'member',
    String gender = 'Male',
    String dob = '',
    String bloodGroup = '',
    String occupation = '',
    String qualification = '',
    String nativePlace = '',
    String city = 'Vapi',
    String verificationToken = '',
    bool adminCreated = false,
    String adminId = '',
  }) async {
    return await _post({
      'action': 'registerMember',
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'phone': phone,
      'email': email,
      'role': role.toLowerCase(),
      'gender': gender,
      'dob': dob,
      'blood_group': bloodGroup,
      'occupation': occupation,
      'qualification': qualification,
      'native_place': nativePlace,
      'city': city,
      'verification_token': verificationToken,
      'admin_created': adminCreated,
      if (adminId.isNotEmpty) 'admin_id': adminId,
    });
  }

  /// Update an existing member's fields in Google Sheets (Admin)
  Future<Map<String, dynamic>> updateMember({
    required Map<String, dynamic> memberData,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'updateMember',
      'admin_id': adminId,
      ...memberData,
    });
  }

  /// Update member verification status (Admin Approve / Unverify)
  Future<Map<String, dynamic>> updateMemberVerification({
    required String memberId,
    required bool verified,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'updateVerification',
      'member_id': memberId,
      'verified': verified,
      'admin_id': adminId,
    });
  }

  /// 3. Update Member Role (Admin only: member, committee, trustee, admin)
  Future<Map<String, dynamic>> updateMemberRole({
    required String memberId,
    required String newRole,
    String designation = '',
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'updateRole',
      'member_id': memberId,
      'new_role': newRole,
      'role': newRole,
      if (designation.trim().isNotEmpty) 'designation': designation.trim(),
      'admin_id': adminId,
    });
  }

  /// Delete a member record from Google Sheets (Admin only)
  Future<Map<String, dynamic>> deleteMember({
    required String memberId,
    String phone = '',
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'deleteMember',
      'member_id': memberId,
      'phone': phone,
      'admin_id': adminId,
    });
  }

  /// 4. Fetch Events with Real-time Attendance Counts
  Future<List<dynamic>?> getEvents() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getEvents'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching events from sheet: $e');
    }
    return null;
  }

  /// 5. Create New Event (Admin only)
  Future<Map<String, dynamic>> createEvent({
    String? eventId,
    required String title,
    required String date,
    required String time,
    required String location,
    required String description,
    String status = 'Active Check-In',
    required String createdBy,
    bool? postToFacebook,
    bool? postToInstagram,
  }) async {
    return await _post({
      'action': 'createEvent',
      if (eventId != null && eventId.isNotEmpty) 'event_id': eventId,
      'title': title,
      'date': date,
      'time': time,
      'location': location,
      'description': description,
      'status': status,
      'created_by': createdBy,
      'post_to_facebook': ?postToFacebook,
      'post_to_instagram': ?postToInstagram,
    });
  }

  /// Update an existing Event (Admin only)
  Future<Map<String, dynamic>> updateEvent({
    required String eventId,
    required String title,
    required String date,
    required String time,
    required String location,
    required String description,
    required String status,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'updateEvent',
      'event_id': eventId,
      'title': title,
      'date': date,
      'time': time,
      'location': location,
      'description': description,
      'status': status,
      'admin_id': adminId,
    });
  }

  /// Delete an Event (Admin only)
  Future<Map<String, dynamic>> deleteEvent({
    required String eventId,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'deleteEvent',
      'event_id': eventId,
      'admin_id': adminId,
    });
  }

  /// Fetch Notices from Google Sheets
  Future<List<dynamic>?> getNotices() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getNotices'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching notices from sheet: $e');
    }
    return null;
  }

  /// Publish Notice (Admin only)
  Future<Map<String, dynamic>> publishNotice({
    String? noticeId,
    required String title,
    required String description,
    required String priority,
    required bool pinned,
    required String publishedBy,
    String targetRole = 'all',
    String status = 'published',
    String publishedDate = '',
    String imageUrl = '',
    String attachment = '',
    String attachmentName = '',
    String linkUrl = '',
    bool? postToFacebook,
    bool? postToInstagram,
  }) async {
    return await _post({
      'action': 'publishNotice',
      if (noticeId != null && noticeId.isNotEmpty) 'notice_id': noticeId,
      'title': title,
      'description': description,
      'priority': priority,
      'pinned': pinned,
      'published_by': publishedBy,
      'target_role': targetRole,
      'status': status,
      if (publishedDate.isNotEmpty) 'published_date': publishedDate,
      if (imageUrl.isNotEmpty) 'image_url': imageUrl,
      if (attachment.isNotEmpty) 'attachment': attachment,
      if (attachmentName.isNotEmpty) 'attachment_name': attachmentName,
      if (linkUrl.isNotEmpty) 'link_url': linkUrl,
      'post_to_facebook': ?postToFacebook,
      'post_to_instagram': ?postToInstagram,
    });
  }

  /// Update Notice (Admin only)
  Future<Map<String, dynamic>> updateNotice({
    required String noticeId,
    required String title,
    required String description,
    required String priority,
    required bool pinned,
    required String publishedBy,
    String targetRole = 'all',
    String status = 'published',
    String adminId = 'Admin',
    String imageUrl = '',
    String attachment = '',
    String attachmentName = '',
    String linkUrl = '',
  }) async {
    return await _post({
      'action': 'updateNotice',
      'notice_id': noticeId,
      'title': title,
      'description': description,
      'priority': priority,
      'pinned': pinned,
      'published_by': publishedBy,
      'target_role': targetRole,
      'status': status,
      'admin_id': adminId,
      'image_url': imageUrl,
      'attachment': attachment,
      'attachment_name': attachmentName,
      'link_url': linkUrl,
    });
  }

  /// Delete Notice (Admin only)
  Future<Map<String, dynamic>> deleteNotice({
    required String noticeId,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'deleteNotice',
      'notice_id': noticeId,
      'admin_id': adminId,
    });
  }

  /// Fetch Businesses from Google Sheets
  Future<List<dynamic>?> getBusinesses() async {
    try {
      final response = await _doGet(
        Uri.parse('$webAppUrl?action=getBusinesses'),
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching businesses from sheet: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> upsertBusiness(
    Map<String, dynamic> bizJson,
  ) async {
    return await _post({'action': 'upsertBusiness', ...bizJson});
  }

  Future<Map<String, dynamic>> deleteBusinessRemote(
    String id, {
    String actorId = '',
  }) async {
    return await _post({
      'action': 'deleteBusiness',
      'id': id,
      if (actorId.isNotEmpty) 'actor_id': actorId,
    });
  }

  /// Fetch Job Profiles from Google Sheets
  Future<List<dynamic>?> getJobs() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getJobs'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching jobs from sheet: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> upsertJob(Map<String, dynamic> jobJson) async {
    return await _post({'action': 'upsertJob', ...jobJson});
  }

  Future<Map<String, dynamic>> deleteJobRemote(
    String id, {
    String actorId = '',
  }) async {
    return await _post({
      'action': 'deleteJob',
      'id': id,
      if (actorId.isNotEmpty) 'actor_id': actorId,
    });
  }

  /// Fetch Matrimonial Profiles from Google Sheets
  Future<List<dynamic>?> getMatrimonial() async {
    try {
      final response = await _doGet(
        Uri.parse('$webAppUrl?action=getMatrimonial'),
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching matrimonial from sheet: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> upsertMatrimonial(
    Map<String, dynamic> matJson,
  ) async {
    return await _post({'action': 'upsertMatrimonial', ...matJson});
  }

  Future<Map<String, dynamic>> deleteMatrimonialRemote(
    String id, {
    String actorId = '',
  }) async {
    return await _post({
      'action': 'deleteMatrimonial',
      'id': id,
      if (actorId.isNotEmpty) 'actor_id': actorId,
    });
  }

  Future<List<Map<String, dynamic>>?> getTrustees() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getTrustees'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['data'] is List) {
          return (data['data'] as List).cast<Map<String, dynamic>>();
        }
      }
    } catch (e) {
      debugPrint('Error fetching trustees from sheet: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>> upsertTrustee(
    Map<String, dynamic> trusteeJson, {
    String adminId = 'slps-admin-01',
  }) async {
    return await _post({
      'action': 'upsertTrustee',
      'admin_id': adminId,
      ...trusteeJson,
    });
  }

  Future<Map<String, dynamic>> deleteTrusteeRemote(
    String id, {
    String adminId = 'slps-admin-01',
  }) async {
    return await _post({
      'action': 'deleteTrustee',
      'admin_id': adminId,
      'id': id,
    });
  }

  /// 6. Mark Attendance on QR Scan (Committee role)
  Future<Map<String, dynamic>> markAttendance({
    required String eventId,
    required String qrCodeOrMemberId,
    required String scannedById,
    required String scannedByName,
  }) async {
    return await _post({
      'action': 'markAttendance',
      'event_id': eventId,
      'qr_code': qrCodeOrMemberId,
      'scanned_by_id': scannedById,
      'scanned_by_name': scannedByName,
    });
  }

  /// 7. Fetch Attendance list for a specific event
  Future<Map<String, dynamic>> getEventAttendance(String eventId) async {
    return await _post({'action': 'getEventAttendance', 'event_id': eventId});
  }

  /// 8. Fetch Dashboard KPIs
  Future<Map<String, dynamic>> getDashboardKPIs() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getKPIs'))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['data'] != null) {
          return data['data'] as Map<String, dynamic>;
        }
      }
    } catch (_) {}
    return {};
  }

  /// 9. Fetch 24x7 Lifetime Audit Logs (Chief Admin only)
  Future<List<dynamic>?> getAuditLogs({required String adminId}) async {
    try {
      final resp = await _post({'action': 'getAuditLogs', 'admin_id': adminId});
      if (resp['status'] == 'success' && resp['data'] is List) {
        return resp['data'] as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Error fetching audit logs: $e');
    }
    return null;
  }

  /// Append a client-side activity log entry to Google Sheets Audit_Logs
  Future<Map<String, dynamic>> appendAuditLog({
    required String logId,
    required String logAction,
    required String performedBy,
    required String details,
    required String category,
    required bool suspicious,
    required String timestamp,
    required String isoTimestamp,
  }) async {
    return await _post({
      'action': 'appendAuditLog',
      'log_id': logId,
      'log_action': logAction,
      'performed_by': performedBy,
      'details': details,
      'category': category,
      'suspicious': suspicious,
      'timestamp': timestamp,
      'iso_timestamp': isoTimestamp,
    });
  }

  /// Verify Chief Admin login remotely against backend ScriptProperties
  Future<Map<String, dynamic>> verifyChiefAdminLogin({
    required String username,
    required String password,
  }) async {
    return await _post({
      'action': 'verifyChiefAdminLogin',
      'username': username,
      'password': password,
    });
  }

  /// Update Chief Admin username and/or password on backend
  Future<Map<String, dynamic>> updateChiefAdminCredentials({
    required String adminId,
    required String currentPassword,
    required String newUsername,
    String newPassword = '',
  }) async {
    return await _post({
      'action': 'updateChiefAdminCredentials',
      'admin_id': adminId,
      'current_password': currentPassword,
      'new_username': newUsername,
      if (newPassword.isNotEmpty) 'new_password': newPassword,
    });
  }

  /// Register this device's FCM token with the backend for live push notifications.
  Future<Map<String, dynamic>> registerFcmToken({
    required String token,
    required String memberId,
    String role = 'Member',
    String platform = 'android',
    String appVersion = '',
  }) async {
    return await _post({
      'action': 'registerFcmToken',
      'token': token,
      'member_id': memberId,
      'role': role,
      'platform': platform,
      if (appVersion.isNotEmpty) 'app_version': appVersion,
    });
  }

  /// Fetch latest published Play Store / App Store version info from backend.
  Future<Map<String, dynamic>> fetchAppVersion() async {
    try {
      final baseUri = Uri.parse(webAppUrl);
      final uri = baseUri.replace(
        queryParameters: {
          ...baseUri.queryParameters,
          'action': 'getAppVersion',
        },
      );
      final response = await _doGet(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      }
    } catch (e) {
      debugPrint('SheetApiService.fetchAppVersion error: $e');
    }
    return {'status': 'error', 'message': 'Unable to check app version.'};
  }

  /// Publish a new store version and send push notifications only to outdated devices.
  Future<Map<String, dynamic>> publishAppUpdate({
    required String adminId,
    required String latestVersion,
    required int latestBuild,
    String playStoreUrl = '',
    String appStoreUrl = '',
    String releaseNotes = '',
    bool forceUpdate = false,
  }) async {
    return await _post({
      'action': 'publishAppUpdate',
      'admin_id': adminId,
      'latest_version': latestVersion,
      'latest_build': latestBuild,
      if (playStoreUrl.isNotEmpty) 'play_store_url': playStoreUrl,
      if (appStoreUrl.isNotEmpty) 'app_store_url': appStoreUrl,
      'release_notes': releaseNotes,
      'force_update': forceUpdate,
    });
  }

  /// Deactivate this device's FCM token on sign-out.
  Future<Map<String, dynamic>> unregisterFcmToken({
    required String token,
  }) async {
    return await _post({'action': 'unregisterFcmToken', 'token': token});
  }

  /// Fetch saved Chief Admin custom notification templates.
  Future<List<Map<String, dynamic>>?> getCustomNotifications({
    required String actorId,
  }) async {
    try {
      final uri = Uri.parse(
        '$webAppUrl?action=getCustomNotifications&actor_id=${Uri.encodeQueryComponent(actorId)}',
      );
      final response = await _doGet(uri).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return (data['data'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    } catch (e) {
      debugPrint('SheetApiService.getCustomNotifications error: $e');
    }
    return null;
  }

  /// Save (and optionally immediately send) a Chief Admin custom notification.
  Future<Map<String, dynamic>> saveCustomNotification({
    required String actorId,
    String? id,
    required String title,
    required String body,
    String targetRole = 'all',
    bool sendNow = true,
  }) async {
    return await _post({
      'action': 'saveCustomNotification',
      'actor_id': actorId,
      if (id != null && id.isNotEmpty) 'id': id,
      'title': title,
      'body': body,
      'target_role': targetRole,
      'send_now': sendNow,
    });
  }

  /// Re-send / repeat an existing saved Chief Admin custom notification.
  Future<Map<String, dynamic>> sendCustomNotification({
    required String actorId,
    required String id,
  }) async {
    return await _post({
      'action': 'sendCustomNotification',
      'actor_id': actorId,
      'id': id,
    });
  }

  /// Delete a saved Chief Admin custom notification template.
  Future<Map<String, dynamic>> deleteCustomNotification({
    required String actorId,
    required String id,
  }) async {
    return await _post({
      'action': 'deleteCustomNotification',
      'actor_id': actorId,
      'id': id,
    });
  }

  /// Fetch all advertisements from the backend.
  Future<List<dynamic>?> getAds() async {
    try {
      final response = await _doGet(Uri.parse('$webAppUrl?action=getAds'))
          .timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map &&
            data['status'] == 'success' &&
            data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching ads from backend: $e');
    }
    return null;
  }

  /// Create or update an advertisement on the backend (Admin / Chief Admin).
  Future<Map<String, dynamic>> upsertAd({
    required String id,
    required String title,
    String subtitle = '',
    String sponsorName = 'Sponsored',
    String mediaType = 'image',
    required String mediaUrl,
    String actionUrl = '',
    String instagramUrl = '',
    String facebookUrl = '',
    String ctaLabel = '',
    bool isActive = true,
    int? durationSeconds,
    String adminId = 'Admin',
  }) async {
    return await _post({
      'action': 'upsertAd',
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'sponsor_name': sponsorName,
      'media_type': mediaType,
      'media_url': mediaUrl,
      'action_url': actionUrl,
      'instagram_url': instagramUrl,
      'facebook_url': facebookUrl,
      'cta_label': ctaLabel,
      'is_active': isActive,
      'duration_seconds': ?durationSeconds,
      'admin_id': adminId,
    });
  }

  /// Delete an advertisement on the backend (Admin / Chief Admin).
  Future<Map<String, dynamic>> deleteAd({
    required String id,
    String adminId = 'Admin',
  }) async {
    return await _post({'action': 'deleteAd', 'id': id, 'admin_id': adminId});
  }

  /// Fetch cached Facebook & Instagram posts for the Samaj Social Feed.
  Future<Map<String, dynamic>?> getSocialFeed() async {
    try {
      final response = await _doGet(
        Uri.parse('$webAppUrl?action=getSocialFeed'),
      ).timeout(const Duration(seconds: 25));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['status'] == 'success') {
          return data;
        }
      }
    } catch (e) {
      debugPrint('Error fetching social feed: $e');
    }
    return null;
  }

  /// Fetch Meta Graph API settings (Admin / Chief Admin).
  Future<Map<String, dynamic>> getSocialSettings({
    String adminId = 'Admin',
  }) async {
    return await _post({'action': 'getSocialSettings', 'admin_id': adminId});
  }

  /// Save Meta Graph API settings (Admin / Chief Admin).
  Future<Map<String, dynamic>> saveSocialSettings({
    String adminId = 'Admin',
    String? fbPageId,
    String? igAccountId,
    String? pageAccessToken,
    String? fbPageUrl,
    String? igHandle,
    bool? autopostNotices,
    bool? autopostEvents,
  }) async {
    return await _post({
      'action': 'saveSocialSettings',
      'admin_id': adminId,
      'fb_page_id': ?fbPageId,
      'ig_account_id': ?igAccountId,
      if (pageAccessToken != null && pageAccessToken.trim().isNotEmpty)
        'page_access_token': pageAccessToken.trim(),
      'fb_page_url': ?fbPageUrl,
      'ig_handle': ?igHandle,
      'autopost_notices': ?autopostNotices,
      'autopost_events': ?autopostEvents,
    });
  }

  /// Force sync of Facebook & Instagram posts from Meta Graph API (Admin / Chief Admin).
  Future<Map<String, dynamic>> syncSocialFeed({
    String adminId = 'Admin',
  }) async {
    return await _post({'action': 'syncSocialFeed', 'admin_id': adminId});
  }

  /// Fetch events attended by a specific member or family member.
  Future<List<dynamic>?> getMyAttendedEvents(String memberId) async {
    final clean = memberId.trim();
    if (clean.isEmpty) return [];
    try {
      final response = await _doGet(
        Uri.parse(
          '$webAppUrl?action=getMyAttendedEvents&member_id=${Uri.encodeQueryComponent(clean)}',
        ),
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['status'] == 'success' && data['data'] is List) {
          return data['data'] as List<dynamic>;
        }
      }
    } catch (e) {
      debugPrint('Error fetching attended events: $e');
    }
    return null;
  }

  /// Manually publish a post to Facebook Page and/or Instagram Business (Admin / Chief Admin).
  Future<Map<String, dynamic>> publishToSocial({
    String adminId = 'Admin',
    required String message,
    String imageUrl = '',
    String linkUrl = '',
    bool postToFacebook = true,
    bool postToInstagram = false,
  }) async {
    return await _post({
      'action': 'publishToSocial',
      'admin_id': adminId,
      'message': message,
      if (imageUrl.isNotEmpty) 'image_url': imageUrl,
      if (linkUrl.isNotEmpty) 'link_url': linkUrl,
      'post_to_facebook': postToFacebook,
      'post_to_instagram': postToInstagram,
    });
  }

  /// Fetch synced Terms & Policy from Hostinger.
  Future<Map<String, dynamic>?> getTermsPolicy() async {
    try {
      final response = await _doGet(
        Uri.parse('$webAppUrl?action=getTermsPolicy'),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data['status'] == 'success' && data['data'] is Map) {
          return Map<String, dynamic>.from(data['data'] as Map);
        }
      }
    } catch (e) {
      debugPrint('Error fetching terms & policy: $e');
    }
    return null;
  }
}
