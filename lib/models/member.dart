import 'dart:convert';

class Address {
  final String house;
  final String street;
  final String city;
  final String district;
  final String state;
  final String pincode;

  Address({
    this.house = '',
    this.street = '',
    this.city = '',
    this.district = '',
    this.state = 'Gujarat',
    this.pincode = '',
  });

  factory Address.fromJson(Map<String, dynamic> json) {
    return Address(
      house: json['house']?.toString() ?? '',
      street: json['street']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      state: json['state']?.toString() ?? 'Gujarat',
      pincode: json['pincode']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'house': house,
      'street': street,
      'city': city,
      'district': district,
      'state': state,
      'pincode': pincode,
    };
  }

  Address copyWith({
    String? house,
    String? street,
    String? city,
    String? district,
    String? state,
    String? pincode,
  }) {
    return Address(
      house: house ?? this.house,
      street: street ?? this.street,
      city: city ?? this.city,
      district: district ?? this.district,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
    );
  }

  static Address parseDynamic(dynamic raw, {Address? fallback}) {
    final base = fallback ?? Address();
    if (raw is Map) {
      return Address.fromJson(Map<String, dynamic>.from(raw));
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map) {
            return Address.fromJson(Map<String, dynamic>.from(decoded));
          }
        } catch (_) {}
        return base.copyWith(street: trimmed);
      }
    }
    return base;
  }

  String get fullAddress {
    final parts = [house, street, city, district, state, pincode]
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.join(', ');
  }
}

class Member {
  final String id;
  final String firstName;
  final String middleName;
  final String lastName;
  final String phone;
  final String email;
  final String dateOfBirth;
  final String gender;
  final String maritalStatus;
  final String bloodGroup;
  final String occupation;
  final String qualification;
  final String nativePlace;
  final String membershipType;
  final String role;
  final String designation;
  final String joinedDate;
  final bool verified;
  final bool phoneVerified;
  final String avatar;
  final Address permanentAddress;
  final Address nativeAddress;

  Member({
    required this.id,
    required this.firstName,
    this.middleName = '',
    required this.lastName,
    required this.phone,
    required this.email,
    required this.dateOfBirth,
    required this.gender,
    this.maritalStatus = '',
    this.bloodGroup = '',
    this.occupation = '',
    this.qualification = '',
    this.nativePlace = '',
    this.membershipType = 'Active Life Member',
    this.role = 'Member',
    this.designation = '',
    this.joinedDate = '14 Jan 2024',
    this.verified = true,
    this.phoneVerified = false,
    this.avatar = '',
    Address? permanentAddress,
    Address? nativeAddress,
  })  : permanentAddress = permanentAddress ?? Address(),
        nativeAddress = nativeAddress ?? Address();

  String get fullName {
    if (middleName.isEmpty) return '$firstName $lastName';
    return '$firstName $middleName $lastName';
  }

  /// Tokenized search across first, middle, last name, ID, phone, occupation,
  /// native place, and city so partial or out-of-order name queries match.
  bool matchesSearch(String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    final tokens =
        trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return true;

    final haystack = [
      firstName,
      middleName,
      lastName,
      fullName,
      id,
      phone,
      occupation,
      nativePlace,
      permanentAddress.city,
    ].join(' ').toLowerCase();

    return tokens.every((token) => haystack.contains(token));
  }

  /// Normalizes raw role strings (e.g. from Google Sheets) to canonical UI role names.
  static String normalizeRole(String? rawRole, {String? membershipType}) {
    final normalized = (rawRole ?? '').trim().toLowerCase();
    if (normalized.contains('admin')) return 'Admin';
    if (normalized.contains('trustee')) return 'Trustee';
    if (normalized.contains('committe') || normalized.contains('committer')) {
      return 'Committee Member';
    }
    if (normalized.isNotEmpty) return 'Member';

    final memType = (membershipType ?? '').trim().toLowerCase();
    if (memType.contains('admin')) return 'Admin';
    if (memType.contains('trustee')) return 'Trustee';
    if (memType.contains('committe') || memType.contains('committer')) {
      return 'Committee Member';
    }
    return 'Member';
  }

  bool get isAdminRole =>
      role.trim().toLowerCase().contains('admin') ||
      membershipType.trim().toLowerCase().contains('admin');

  bool get isCommitteeRole {
    final r = role.trim().toLowerCase();
    final mt = membershipType.trim().toLowerCase();
    return r.contains('committe') ||
        r.contains('committer') ||
        mt.contains('committe');
  }

  bool get isTrusteeRole =>
      role.trim().toLowerCase().contains('trustee') ||
      membershipType.trim().toLowerCase().contains('trustee');

  bool get isCommitteeOrTrustee => isCommitteeRole || isTrusteeRole;

  /// Chief Admin has no member profile; only `chief_admin` system role (if any) qualifies.
  /// `SLPS-2026-1001` (+91 9408191506) is a regular Admin, not Chief Admin.
  bool get isChiefAdminMember {
    return role.trim().toLowerCase() == 'chief_admin';
  }

  Member copyWith({
    String? id,
    String? firstName,
    String? middleName,
    String? lastName,
    String? phone,
    String? email,
    String? dateOfBirth,
    String? gender,
    String? maritalStatus,
    String? bloodGroup,
    String? occupation,
    String? qualification,
    String? nativePlace,
    String? membershipType,
    String? role,
    String? designation,
    String? joinedDate,
    bool? verified,
    bool? phoneVerified,
    String? avatar,
    Address? permanentAddress,
    Address? nativeAddress,
  }) {
    return Member(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      middleName: middleName ?? this.middleName,
      lastName: lastName ?? this.lastName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      occupation: occupation ?? this.occupation,
      qualification: qualification ?? this.qualification,
      nativePlace: nativePlace ?? this.nativePlace,
      membershipType: membershipType ?? this.membershipType,
      role: role ?? this.role,
      designation: designation ?? this.designation,
      joinedDate: joinedDate ?? this.joinedDate,
      verified: verified ?? this.verified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      avatar: avatar ?? this.avatar,
      permanentAddress: permanentAddress ?? this.permanentAddress,
      nativeAddress: nativeAddress ?? this.nativeAddress,
    );
  }

  factory Member.fromJson(Map<String, dynamic> json) {
    String fName = json['first_name']?.toString() ?? '';
    String mName = json['middle_name']?.toString() ?? '';
    String lName = json['last_name']?.toString() ?? '';

    // Fallback if 'name' was single string
    if (fName.isEmpty && json['name'] != null) {
      final parts = (json['name'] as String).split(' ');
      if (parts.isNotEmpty) fName = parts[0];
      if (parts.length > 2) {
        mName = parts.sublist(1, parts.length - 1).join(' ');
        lName = parts.last;
      } else if (parts.length == 2) {
        lName = parts[1];
      }
    }

    final role = normalizeRole(
      json['role']?.toString(),
      membershipType: json['membership_type']?.toString(),
    );

    final rawPhone = (json['phone']?.toString() ?? '').replaceFirst(RegExp(r"^'+"), '').trim();

    bool parsedVerified;
    final rawVer = json['verified'];
    if (rawVer is bool) {
      parsedVerified = rawVer;
    } else if (rawVer != null && rawVer.toString().trim().isNotEmpty) {
      final vStr = rawVer.toString().trim().toLowerCase();
      parsedVerified = (vStr == 'true' || vStr == 'verified' || vStr == '1');
    } else {
      final statusStr = (json['status']?.toString() ?? '').trim().toLowerCase();
      parsedVerified = (statusStr == 'active' || statusStr == 'verified');
    }

    final rawPhoneVer = json['phone_verified'];
    final bool parsedPhoneVerified = rawPhoneVer is bool
        ? rawPhoneVer
        : (rawPhoneVer?.toString().trim().toLowerCase() == 'true');

    return Member(
      id: json['id']?.toString() ?? json['member_id']?.toString() ?? 'SLPS-2026-1001',
      firstName: fName.isNotEmpty ? fName : 'Member',
      middleName: mName,
      lastName: lName,
      phone: rawPhone,
      email: json['email']?.toString() ?? '',
      dateOfBirth: json['dob']?.toString() ?? json['date_of_birth']?.toString() ?? '2000-01-01',
      gender: json['gender']?.toString() ?? 'Male',
      maritalStatus: json['marital_status']?.toString() ?? '',
      bloodGroup: json['blood']?.toString() ?? json['blood_group']?.toString() ?? '',
      occupation: json['occupation']?.toString() ?? '',
      qualification: json['qualification']?.toString() ?? '',
      nativePlace: json['native_place']?.toString() ?? json['city']?.toString() ?? 'Vapi',
      membershipType: json['membership_type']?.toString() ?? 'Active Life Member',
      role: role,
      designation: json['designation']?.toString() ?? '',
      joinedDate: json['joined_date']?.toString() ??
          json['created_at']?.toString() ??
          '14 Jan 2024',
      verified: parsedVerified,
      phoneVerified: parsedPhoneVerified,
      avatar: json['avatar']?.toString() ?? '',
      permanentAddress: json['permanent_address'] != null
          ? Address.parseDynamic(
              json['permanent_address'],
              fallback: Address(
                city: json['city']?.toString() ?? 'Vapi',
                district: json['district']?.toString() ?? 'Valsad',
                state: json['state']?.toString() ?? 'Gujarat',
                pincode: json['pincode']?.toString() ?? '',
              ),
            )
          : Address(
              city: json['city']?.toString() ?? 'Vapi',
              district: json['district']?.toString() ?? 'Valsad',
              state: json['state']?.toString() ?? 'Gujarat',
              pincode: json['pincode']?.toString() ?? '',
            ),
      nativeAddress: json['native_address'] != null
          ? Address.parseDynamic(
              json['native_address'],
              fallback: Address(
                city: json['native_place']?.toString() ?? 'Roghel',
              ),
            )
          : Address(
              city: json['native_place']?.toString() ?? 'Roghel',
            ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'phone': phone,
      'email': email,
      'date_of_birth': dateOfBirth,
      'gender': gender,
      'marital_status': maritalStatus,
      'blood_group': bloodGroup,
      'occupation': occupation,
      'qualification': qualification,
      'native_place': nativePlace,
      'membership_type': membershipType,
      'role': role,
      'joined_date': joinedDate,
      'verified': verified,
      'phone_verified': phoneVerified,
      'avatar': avatar,
      'permanent_address': permanentAddress.toJson(),
      'native_address': nativeAddress.toJson(),
    };
  }
}
