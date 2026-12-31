import 'dart:convert';

class FamilyMember {
  final String id;
  final String name;
  final String relation;
  final String dob;
  final String gender;
  final String maritalStatus;
  final String bloodGroup;
  final String phone;
  final String email;
  final String maternalSurname;
  final String occupation;
  final String qualification;
  final String headMemberId;
  final String headMemberName;
  final String nativePlace;
  final String photo;
  final String role;

  FamilyMember({
    required this.id,
    required this.name,
    required this.relation,
    required this.dob,
    this.gender = 'Male',
    this.maritalStatus = '',
    this.bloodGroup = '',
    this.phone = '',
    this.email = '',
    this.maternalSurname = '',
    this.occupation = '',
    this.qualification = '',
    this.headMemberId = '',
    this.headMemberName = '',
    this.nativePlace = '',
    this.photo = '',
    String? role,
  }) : role = normalizeRole(role);

  static String normalizeRole(String? rawRole) {
    final normalized = (rawRole ?? '').trim().toLowerCase();
    if (normalized.contains('committe') || normalized.contains('committer')) {
      return 'Committee Member';
    }
    return 'Family Member';
  }

  bool get isCommitteeRole {
    final r = role.trim().toLowerCase();
    return r.contains('committe') || r.contains('committer');
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'relation': relation,
    'dob': dob,
    'gender': gender,
    'marital_status': maritalStatus,
    'blood_group': bloodGroup,
    'phone': phone,
    'email': email,
    'maternal_surname': maternalSurname,
    'occupation': occupation,
    'qualification': qualification,
    'head_member_id': headMemberId,
    'head_member_name': headMemberName,
    'native_place': nativePlace,
    'photo': photo,
    'role': role,
  };

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
    id: json['id'] ?? '',
    name: json['name'] ?? '',
    relation: json['relation'] ?? '',
    dob: json['dob'] ?? '',
    gender: json['gender'] ?? 'Male',
    maritalStatus: json['marital_status'] ?? '',
    bloodGroup: json['blood_group'] ?? '',
    phone: json['phone'] ?? '',
    email: json['email'] ?? '',
    maternalSurname: json['maternal_surname'] ?? '',
    occupation: json['occupation'] ?? '',
    qualification: json['qualification'] ?? '',
    headMemberId: json['head_member_id'] ?? '',
    headMemberName: json['head_member_name'] ?? '',
    nativePlace: json['native_place'] ?? '',
    photo: json['photo']?.toString() ?? '',
    role: normalizeRole(json['role']?.toString()),
  );

  FamilyMember copyWith({
    String? id,
    String? name,
    String? relation,
    String? dob,
    String? gender,
    String? maritalStatus,
    String? bloodGroup,
    String? phone,
    String? email,
    String? maternalSurname,
    String? occupation,
    String? qualification,
    String? headMemberId,
    String? headMemberName,
    String? nativePlace,
    String? photo,
    String? role,
  }) => FamilyMember(
    id: id ?? this.id,
    name: name ?? this.name,
    relation: relation ?? this.relation,
    dob: dob ?? this.dob,
    gender: gender ?? this.gender,
    maritalStatus: maritalStatus ?? this.maritalStatus,
    bloodGroup: bloodGroup ?? this.bloodGroup,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    maternalSurname: maternalSurname ?? this.maternalSurname,
    occupation: occupation ?? this.occupation,
    qualification: qualification ?? this.qualification,
    headMemberId: headMemberId ?? this.headMemberId,
    headMemberName: headMemberName ?? this.headMemberName,
    nativePlace: nativePlace ?? this.nativePlace,
    photo: photo ?? this.photo,
    role: role ?? this.role,
  );

  /// Encodes this family member profile into a self-contained QR payload.
  String buildQrPayload({
    String headId = '',
    String headName = '',
    String headNativePlace = '',
  }) {
    final resolvedHeadId = headMemberId.isNotEmpty ? headMemberId : headId;
    final resolvedHeadName = headMemberName.isNotEmpty
        ? headMemberName
        : headName;
    final resolvedNative = nativePlace.isNotEmpty
        ? nativePlace
        : headNativePlace;
    return 'SLPS-FAMILY:${jsonEncode({'v': 1, 'type': 'family_member', 'id': id, 'head_id': resolvedHeadId, 'head_name': resolvedHeadName, 'name': name, 'relation': relation, 'dob': dob, 'gender': gender, 'marital_status': maritalStatus, 'blood_group': bloodGroup, 'phone': phone, 'email': email, 'maternal_surname': maternalSurname, 'occupation': occupation, 'qualification': qualification, 'native_place': resolvedNative, 'role': role})}';
  }

  /// Parses an `SLPS-FAMILY:{...}` QR payload back into a [FamilyMember].
  static FamilyMember? tryParseQrPayload(String raw) {
    final trimmed = raw.trim();
    if (!trimmed.startsWith('SLPS-FAMILY:')) return null;
    final jsonPart = trimmed.substring('SLPS-FAMILY:'.length).trim();
    try {
      final decoded = jsonDecode(jsonPart);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);
      final id = (map['id'] ?? '').toString().trim();
      final name = (map['name'] ?? '').toString().trim();
      if (id.isEmpty || name.isEmpty) return null;
      return FamilyMember(
        id: id,
        name: name,
        relation: (map['relation'] ?? 'Family Member').toString(),
        dob: (map['dob'] ?? '').toString(),
        gender: (map['gender'] ?? 'Male').toString(),
        maritalStatus: (map['marital_status'] ?? 'Married').toString(),
        bloodGroup: (map['blood_group'] ?? 'B+').toString(),
        phone: (map['phone'] ?? '').toString(),
        email: (map['email'] ?? '').toString(),
        maternalSurname: (map['maternal_surname'] ?? '').toString(),
        occupation: (map['occupation'] ?? '').toString(),
        qualification: (map['qualification'] ?? '').toString(),
        headMemberId: (map['head_id'] ?? '').toString(),
        headMemberName: (map['head_name'] ?? '').toString(),
        nativePlace: (map['native_place'] ?? '').toString(),
        role: normalizeRole(map['role']?.toString()),
      );
    } catch (_) {
      return null;
    }
  }
}

class BusinessItem {
  final String id;
  final String name;
  final String holderName;
  final String category;
  final String phone;
  final String email;
  final String address;
  final String city;
  final String district;
  final String pincode;
  final bool isOwn;
  final String ownerMemberId;
  final String listedByFamilyId;

  BusinessItem({
    required this.id,
    required this.name,
    required this.holderName,
    required this.category,
    required this.phone,
    required this.email,
    required this.address,
    required this.city,
    this.district = 'Valsad',
    this.pincode = '396191',
    this.isOwn = false,
    this.ownerMemberId = '',
    this.listedByFamilyId = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'holder_name': holderName,
    'category': category,
    'phone': phone,
    'email': email,
    'address': address,
    'city': city,
    'district': district,
    'pincode': pincode,
    'is_own': isOwn,
    'owner_member_id': ownerMemberId,
    'listed_by_family_id': listedByFamilyId,
  };

  factory BusinessItem.fromJson(Map<String, dynamic> json) => BusinessItem(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    holderName: json['holder_name']?.toString() ?? '',
    category: json['category']?.toString() ?? '',
    phone: (json['phone']?.toString() ?? '').replaceFirst(RegExp(r"^'+"), ''),
    email: json['email']?.toString() ?? '',
    address: json['address']?.toString() ?? '',
    city: json['city']?.toString() ?? '',
    district: json['district']?.toString() ?? 'Valsad',
    pincode: json['pincode']?.toString() ?? '396191',
    isOwn: json['is_own'] == true || json['is_own']?.toString() == 'true',
    ownerMemberId: json['owner_member_id']?.toString() ?? '',
    listedByFamilyId: json['listed_by_family_id']?.toString() ?? '',
  );

  BusinessItem copyWith({
    String? id,
    String? name,
    String? holderName,
    String? category,
    String? phone,
    String? email,
    String? address,
    String? city,
    String? district,
    String? pincode,
    bool? isOwn,
    String? ownerMemberId,
    String? listedByFamilyId,
  }) => BusinessItem(
    id: id ?? this.id,
    name: name ?? this.name,
    holderName: holderName ?? this.holderName,
    category: category ?? this.category,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    address: address ?? this.address,
    city: city ?? this.city,
    district: district ?? this.district,
    pincode: pincode ?? this.pincode,
    isOwn: isOwn ?? this.isOwn,
    ownerMemberId: ownerMemberId ?? this.ownerMemberId,
    listedByFamilyId: listedByFamilyId ?? this.listedByFamilyId,
  );
}

class JobProfile {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String qualification;
  final String occupation;
  final List<String> skills;
  final String experience;
  final String company;
  final String position;
  final String location;
  final int salary;
  final String resume;
  final String jobType;
  final String availability;
  final bool isOwn;
  final String ownerMemberId;
  final String listedByFamilyId;

  JobProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.email,
    required this.qualification,
    required this.occupation,
    required this.skills,
    required this.experience,
    required this.company,
    required this.position,
    required this.location,
    required this.salary,
    this.resume = 'Resume.pdf',
    this.jobType = 'Full Time',
    this.availability = 'Open to Opportunities',
    this.isOwn = false,
    this.ownerMemberId = '',
    this.listedByFamilyId = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'email': email,
    'qualification': qualification,
    'occupation': occupation,
    'skills': skills,
    'experience': experience,
    'company': company,
    'position': position,
    'location': location,
    'salary': salary,
    'resume': resume,
    'job_type': jobType,
    'availability': availability,
    'is_own': isOwn,
    'owner_member_id': ownerMemberId,
    'listed_by_family_id': listedByFamilyId,
  };

  static List<String> _parseSkills(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      final trimmed = raw.trim();
      if (trimmed.startsWith('[')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is List) {
            return decoded
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList();
          }
        } catch (_) {}
      }
      return trimmed
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return [];
  }

  factory JobProfile.fromJson(Map<String, dynamic> json) => JobProfile(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    phone: (json['phone']?.toString() ?? '').replaceFirst(RegExp(r"^'+"), ''),
    email: json['email']?.toString() ?? '',
    qualification: json['qualification']?.toString() ?? '',
    occupation: json['occupation']?.toString() ?? '',
    skills: _parseSkills(json['skills']),
    experience: json['experience']?.toString() ?? '',
    company: json['company']?.toString() ?? '',
    position: json['position']?.toString() ?? '',
    location: json['location']?.toString() ?? '',
    salary: json['salary'] is int
        ? json['salary']
        : int.tryParse(json['salary']?.toString() ?? '0') ?? 0,
    resume: json['resume']?.toString() ?? 'Resume.pdf',
    jobType: json['job_type']?.toString() ?? 'Full Time',
    availability: json['availability']?.toString() ?? 'Open to Opportunities',
    isOwn: json['is_own'] == true || json['is_own']?.toString() == 'true',
    ownerMemberId: json['owner_member_id']?.toString() ?? '',
    listedByFamilyId: json['listed_by_family_id']?.toString() ?? '',
  );

  JobProfile copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? qualification,
    String? occupation,
    List<String>? skills,
    String? experience,
    String? company,
    String? position,
    String? location,
    int? salary,
    String? resume,
    String? jobType,
    String? availability,
    bool? isOwn,
    String? ownerMemberId,
    String? listedByFamilyId,
  }) => JobProfile(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    qualification: qualification ?? this.qualification,
    occupation: occupation ?? this.occupation,
    skills: skills ?? this.skills,
    experience: experience ?? this.experience,
    company: company ?? this.company,
    position: position ?? this.position,
    location: location ?? this.location,
    salary: salary ?? this.salary,
    resume: resume ?? this.resume,
    jobType: jobType ?? this.jobType,
    availability: availability ?? this.availability,
    isOwn: isOwn ?? this.isOwn,
    ownerMemberId: ownerMemberId ?? this.ownerMemberId,
    listedByFamilyId: listedByFamilyId ?? this.listedByFamilyId,
  );
}

class MatrimonialProfile {
  final String id;
  final String name;
  final String phone;
  final String gender;
  final String dob;
  final String height;
  final int weight;
  final String maritalStatus;
  final String bloodGroup;
  final String maternalSurname;
  final String qualification;
  final String occupation;
  final String company;
  final int income;
  final String fatherDetails;
  final String motherDetails;
  final int familyMembersCount;
  final String nativePlace;
  final String familyAddress;
  final int prefAgeMin;
  final int prefAgeMax;
  final String prefCity;
  final String prefNotes;
  final String photo;
  final List<String> galleryPhotos;
  final bool isOwn;
  final String ownerMemberId;
  final String listedByFamilyId;

  List<String> get allPhotos {
    final result = <String>[];
    if (photo.trim().isNotEmpty) result.add(photo.trim());
    for (final p in galleryPhotos) {
      final clean = p.trim();
      if (clean.isNotEmpty && !result.contains(clean)) {
        result.add(clean);
      }
    }
    return result;
  }

  MatrimonialProfile({
    required this.id,
    required this.name,
    this.phone = '',
    required this.gender,
    required this.dob,
    required this.height,
    this.weight = 60,
    this.maritalStatus = '',
    this.bloodGroup = '',
    this.maternalSurname = '',
    required this.qualification,
    required this.occupation,
    this.company = '',
    this.income = 600000,
    this.fatherDetails = '',
    this.motherDetails = '',
    this.familyMembersCount = 4,
    required this.nativePlace,
    this.familyAddress = '',
    this.prefAgeMin = 20,
    this.prefAgeMax = 28,
    this.prefCity = 'Vapi / Surat',
    this.prefNotes = '',
    this.photo = '',
    this.galleryPhotos = const [],
    this.isOwn = false,
    this.ownerMemberId = '',
    this.listedByFamilyId = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'gender': gender,
    'dob': dob,
    'height': height,
    'weight': weight,
    'marital_status': maritalStatus,
    'blood_group': bloodGroup,
    'maternal_surname': maternalSurname,
    'qualification': qualification,
    'occupation': occupation,
    'company': company,
    'income': income,
    'father_details': fatherDetails,
    'mother_details': motherDetails,
    'family_members_count': familyMembersCount,
    'native_place': nativePlace,
    'family_address': familyAddress,
    'pref_age_min': prefAgeMin,
    'pref_age_max': prefAgeMax,
    'pref_city': prefCity,
    'pref_notes': prefNotes,
    'photo': photo,
    'gallery_photos': galleryPhotos,
    'is_own': isOwn,
    'owner_member_id': ownerMemberId,
    'listed_by_family_id': listedByFamilyId,
  };

  factory MatrimonialProfile.fromJson(Map<String, dynamic> json) =>
      MatrimonialProfile(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        gender: json['gender']?.toString() ?? 'Male',
        dob: (json['dob']?.toString() ?? '').replaceFirst(RegExp(r"^'+"), ''),
        height: json['height']?.toString() ?? "5 ft 8 in",
        weight: json['weight'] is int
            ? json['weight']
            : int.tryParse(json['weight']?.toString() ?? '60') ?? 60,
        maritalStatus: json['marital_status']?.toString() ?? '',
        bloodGroup: json['blood_group']?.toString() ?? '',
        maternalSurname: json['maternal_surname']?.toString() ?? '',
        qualification: json['qualification']?.toString() ?? '',
        occupation: json['occupation']?.toString() ?? '',
        company: json['company']?.toString() ?? '',
        income: json['income'] is int
            ? json['income']
            : int.tryParse(json['income']?.toString() ?? '0') ?? 0,
        fatherDetails: json['father_details']?.toString() ?? '',
        motherDetails: json['mother_details']?.toString() ?? '',
        familyMembersCount: json['family_members_count'] is int
            ? json['family_members_count']
            : int.tryParse(json['family_members_count']?.toString() ?? '4') ??
                  4,
        nativePlace: json['native_place']?.toString() ?? '',
        familyAddress: json['family_address']?.toString() ?? '',
        prefAgeMin: json['pref_age_min'] is int
            ? json['pref_age_min']
            : int.tryParse(json['pref_age_min']?.toString() ?? '20') ?? 20,
        prefAgeMax: json['pref_age_max'] is int
            ? json['pref_age_max']
            : int.tryParse(json['pref_age_max']?.toString() ?? '28') ?? 28,
        prefCity: json['pref_city']?.toString() ?? '',
        prefNotes: json['pref_notes']?.toString() ?? '',
        photo: json['photo']?.toString() ?? '',
        galleryPhotos: _parseGalleryPhotos(json['gallery_photos']),
        isOwn: json['is_own'] == true || json['is_own']?.toString() == 'true',
        ownerMemberId: json['owner_member_id']?.toString() ?? '',
        listedByFamilyId: json['listed_by_family_id']?.toString() ?? '',
      );

  MatrimonialProfile copyWith({
    String? id,
    String? name,
    String? phone,
    String? gender,
    String? dob,
    String? height,
    int? weight,
    String? maritalStatus,
    String? bloodGroup,
    String? maternalSurname,
    String? qualification,
    String? occupation,
    String? company,
    int? income,
    String? fatherDetails,
    String? motherDetails,
    int? familyMembersCount,
    String? nativePlace,
    String? familyAddress,
    int? prefAgeMin,
    int? prefAgeMax,
    String? prefCity,
    String? prefNotes,
    String? photo,
    List<String>? galleryPhotos,
    bool? isOwn,
    String? ownerMemberId,
    String? listedByFamilyId,
  }) => MatrimonialProfile(
    id: id ?? this.id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    gender: gender ?? this.gender,
    dob: dob ?? this.dob,
    height: height ?? this.height,
    weight: weight ?? this.weight,
    maritalStatus: maritalStatus ?? this.maritalStatus,
    bloodGroup: bloodGroup ?? this.bloodGroup,
    maternalSurname: maternalSurname ?? this.maternalSurname,
    qualification: qualification ?? this.qualification,
    occupation: occupation ?? this.occupation,
    company: company ?? this.company,
    income: income ?? this.income,
    fatherDetails: fatherDetails ?? this.fatherDetails,
    motherDetails: motherDetails ?? this.motherDetails,
    familyMembersCount: familyMembersCount ?? this.familyMembersCount,
    nativePlace: nativePlace ?? this.nativePlace,
    familyAddress: familyAddress ?? this.familyAddress,
    prefAgeMin: prefAgeMin ?? this.prefAgeMin,
    prefAgeMax: prefAgeMax ?? this.prefAgeMax,
    prefCity: prefCity ?? this.prefCity,
    prefNotes: prefNotes ?? this.prefNotes,
    photo: photo ?? this.photo,
    galleryPhotos: galleryPhotos ?? this.galleryPhotos,
    isOwn: isOwn ?? this.isOwn,
    ownerMemberId: ownerMemberId ?? this.ownerMemberId,
    listedByFamilyId: listedByFamilyId ?? this.listedByFamilyId,
  );

  static List<String> _parseGalleryPhotos(dynamic raw) {
    if (raw is List) {
      return raw
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is String && raw.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e?.toString().trim() ?? '')
              .where((e) => e.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    }
    return const [];
  }
}

class CommitteeMember {
  final String memberId;
  final String name;
  final String designation;
  final String occupation;
  final String tenure;
  final String committee;
  final String role;
  final bool isTrustee;
  final String phone;
  final String email;
  final String address;
  final String bio;

  CommitteeMember({
    this.memberId = '',
    required this.name,
    required this.designation,
    this.occupation = '',
    this.tenure = '2024 - 2027',
    required this.committee,
    this.role = 'Committee Member',
    this.isTrustee = false,
    required this.phone,
    required this.email,
    required this.address,
    required this.bio,
  });
}

class TrusteeMember {
  final String id;
  final String memberId;
  final String name;
  final String designation;
  final String appointed;
  final String photo;
  final String phone;
  final String email;
  final String address;
  final String bio;

  TrusteeMember({
    this.id = '',
    this.memberId = '',
    required this.name,
    required this.designation,
    required this.appointed,
    this.photo = '',
    required this.phone,
    required this.email,
    required this.address,
    required this.bio,
  });

  String get resolvedId {
    if (id.trim().isNotEmpty) return id.trim();
    if (memberId.trim().isNotEmpty) return 'MBR-${memberId.trim()}';
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'TR-$slug';
  }

  TrusteeMember copyWith({
    String? id,
    String? memberId,
    String? name,
    String? designation,
    String? appointed,
    String? photo,
    String? phone,
    String? email,
    String? address,
    String? bio,
  }) {
    return TrusteeMember(
      id: id ?? this.id,
      memberId: memberId ?? this.memberId,
      name: name ?? this.name,
      designation: designation ?? this.designation,
      appointed: appointed ?? this.appointed,
      photo: photo ?? this.photo,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      bio: bio ?? this.bio,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': resolvedId,
    'member_id': memberId,
    'name': name,
    'designation': designation,
    'appointed': appointed,
    'photo': photo,
    'phone': phone,
    'email': email,
    'address': address,
    'bio': bio,
  };

  factory TrusteeMember.fromJson(Map<String, dynamic> json) {
    final rawAppointed = (json['appointed'] ?? '').toString().trim();
    final cleanAppointed = rawAppointed.startsWith("'")
        ? rawAppointed.substring(1)
        : rawAppointed;
    return TrusteeMember(
      id: (json['id'] ?? '').toString().trim(),
      memberId: (json['member_id'] ?? json['memberId'] ?? '').toString().trim(),
      name: (json['name'] ?? '').toString().trim(),
      designation: (json['designation'] ?? 'Trustee').toString().trim(),
      appointed: cleanAppointed.isNotEmpty ? cleanAppointed : '2026',
      photo: (json['photo'] ?? '').toString().trim(),
      phone: (json['phone'] ?? '').toString().trim(),
      email: (json['email'] ?? '').toString().trim(),
      address: (json['address'] ?? '').toString().trim(),
      bio: (json['bio'] ?? '').toString().trim(),
    );
  }
}

class AnnouncementItem {
  final String id;
  final String title;
  final String priority;
  final bool pinned;
  final String publishedBy;
  final String publishedDate;
  final String description;
  final String attachment;
  final String attachmentName;
  final String imageUrl;
  final String linkUrl;

  /// Parses [imageUrl] as either a single URL/data URI or a JSON array of
  /// multiple image URLs/data URIs.
  List<String> get imageList {
    final raw = imageUrl.trim();
    if (raw.isEmpty) return const [];
    if (raw.startsWith('[')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    }
    return [raw];
  }

  AnnouncementItem({
    required this.id,
    required this.title,
    this.priority = 'Normal',
    this.pinned = false,
    required this.publishedBy,
    required this.publishedDate,
    required this.description,
    this.attachment = '',
    this.attachmentName = '',
    this.imageUrl = '',
    this.linkUrl = '',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'priority': priority,
    'pinned': pinned,
    'published_by': publishedBy,
    'published_date': publishedDate,
    'description': description,
    'attachment': attachment,
    'attachment_name': attachmentName,
    'image_url': imageUrl,
    'link_url': linkUrl,
  };

  factory AnnouncementItem.fromJson(
    Map<String, dynamic> json,
  ) => AnnouncementItem(
    id: (json['id'] ?? json['notice_id'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    priority: _normalizePriority(json['priority']?.toString()),
    pinned:
        json['pinned'] == true ||
        json['pinned']?.toString().toLowerCase() == 'true',
    publishedBy: (json['published_by'] ?? json['publishedBy'] ?? '').toString(),
    publishedDate:
        (json['published_date'] ??
                json['publishedDate'] ??
                json['created_at'] ??
                '')
            .toString(),
    description: (json['description'] ?? '').toString(),
    attachment: (json['attachment'] ?? '').toString(),
    attachmentName: (json['attachment_name'] ?? json['attachmentName'] ?? '')
        .toString(),
    imageUrl: (json['image_url'] ?? json['imageUrl'] ?? '').toString(),
    linkUrl: (json['link_url'] ?? json['linkUrl'] ?? '').toString(),
  );

  static String _normalizePriority(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    if (lower == 'urgent' || lower == 'high') return 'Urgent';
    if (lower == 'important') return 'Important';
    return 'Normal';
  }

  AnnouncementItem copyWith({
    String? id,
    String? title,
    String? priority,
    bool? pinned,
    String? publishedBy,
    String? publishedDate,
    String? description,
    String? attachment,
    String? attachmentName,
    String? imageUrl,
    String? linkUrl,
  }) => AnnouncementItem(
    id: id ?? this.id,
    title: title ?? this.title,
    priority: priority ?? this.priority,
    pinned: pinned ?? this.pinned,
    publishedBy: publishedBy ?? this.publishedBy,
    publishedDate: publishedDate ?? this.publishedDate,
    description: description ?? this.description,
    attachment: attachment ?? this.attachment,
    attachmentName: attachmentName ?? this.attachmentName,
    imageUrl: imageUrl ?? this.imageUrl,
    linkUrl: linkUrl ?? this.linkUrl,
  );
}

class NotificationItem {
  final String id;
  final String title;
  final String text;
  final String time;
  bool unread;
  final String targetTab;

  NotificationItem({
    required this.id,
    required this.title,
    required this.text,
    required this.time,
    this.unread = true,
    this.targetTab = 'announcements',
  });
}

class AttendanceRecord {
  final String id;
  final String eventId;
  final String memberId;
  final String memberName;
  final String memberPhone;
  final String memberVillage;
  final String checkInTime;
  final String markedByName;
  final String markedByRole;

  AttendanceRecord({
    required this.id,
    required this.eventId,
    required this.memberId,
    required this.memberName,
    this.memberPhone = '',
    this.memberVillage = '',
    required this.checkInTime,
    this.markedByName = 'Committee Officer',
    this.markedByRole = 'Committee Member',
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'event_id': eventId,
    'member_id': memberId,
    'member_name': memberName,
    'member_phone': memberPhone,
    'member_village': memberVillage,
    'check_in_time': checkInTime,
    'marked_by_name': markedByName,
    'marked_by_role': markedByRole,
  };

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) =>
      AttendanceRecord(
        id: json['id'] ?? '',
        eventId: json['event_id'] ?? '',
        memberId: json['member_id'] ?? '',
        memberName: json['member_name'] ?? '',
        memberPhone: json['member_phone'] ?? '',
        memberVillage: json['member_village'] ?? '',
        checkInTime: json['check_in_time'] ?? '',
        markedByName: json['marked_by_name'] ?? 'Committee Officer',
        markedByRole: json['marked_by_role'] ?? 'Committee Member',
      );
}

class EventItem {
  final String id;
  final String title;
  final String description;
  final String date;
  final String startTime;
  final String venue;
  final String status;
  final List<AttendanceRecord> attendees;

  EventItem({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.startTime,
    required this.venue,
    this.status = 'Active Check-In',
    List<AttendanceRecord>? attendees,
  }) : attendees = attendees ?? [];

  int get attendeeCount => attendees.length;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'date': date,
    'start_time': startTime,
    'venue': venue,
    'status': status,
    'attendees': attendees.map((a) => a.toJson()).toList(),
  };

  factory EventItem.fromJson(Map<String, dynamic> json) => EventItem(
    id: (json['id'] ?? json['event_id'] ?? '').toString(),
    title: (json['title'] ?? '').toString(),
    description: (json['description'] ?? '').toString(),
    date: (json['date'] ?? '').toString(),
    startTime: (json['start_time'] ?? json['time'] ?? '').toString(),
    venue: (json['venue'] ?? json['location'] ?? '').toString(),
    status: _normalizeEventStatus(json['status']?.toString()),
    attendees:
        (json['attendees'] as List<dynamic>?)
            ?.whereType<Map>()
            .map((a) => AttendanceRecord.fromJson(Map<String, dynamic>.from(a)))
            .toList() ??
        [],
  );

  static String _normalizeEventStatus(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    if (lower == 'active' || lower == 'active check-in')
      return 'Active Check-In';
    if (lower == 'upcoming') return 'Upcoming';
    if (lower == 'completed' || lower == 'closed') return 'Completed';
    return (raw != null && raw.trim().isNotEmpty)
        ? raw.trim()
        : 'Active Check-In';
  }

  EventItem copyWith({
    String? id,
    String? title,
    String? description,
    String? date,
    String? startTime,
    String? venue,
    String? status,
    List<AttendanceRecord>? attendees,
  }) => EventItem(
    id: id ?? this.id,
    title: title ?? this.title,
    description: description ?? this.description,
    date: date ?? this.date,
    startTime: startTime ?? this.startTime,
    venue: venue ?? this.venue,
    status: status ?? this.status,
    attendees: attendees ?? this.attendees,
  );
}

enum AdMediaType { image, video }

/// Represents a single advertisement displayed in the [AdsBox] on the
/// Member and Family Member dashboard.
class AdItem {
  final String id;
  final String title;
  final String subtitle;
  final String sponsorName;
  final AdMediaType mediaType;
  final String mediaUrl;
  final String actionUrl;
  final String instagramUrl;
  final String facebookUrl;
  final String ctaLabel;
  final bool isActive;
  final int? durationSeconds;

  const AdItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.sponsorName = 'Sponsored',
    this.mediaType = AdMediaType.image,
    this.mediaUrl = '',
    this.actionUrl = '',
    this.instagramUrl = '',
    this.facebookUrl = '',
    this.ctaLabel = '',
    this.isActive = true,
    this.durationSeconds,
  });

  /// Default view duration: 3 seconds for image ads, 10 seconds max for video ads.
  int get effectiveDurationSeconds {
    final custom = durationSeconds;
    if (custom != null && custom > 0) {
      return mediaType == AdMediaType.video ? custom.clamp(1, 10) : custom;
    }
    return mediaType == AdMediaType.video ? 10 : 3;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'sponsor_name': sponsorName,
    'media_type': mediaType.name,
    'media_url': mediaUrl,
    'action_url': actionUrl,
    'instagram_url': instagramUrl,
    'facebook_url': facebookUrl,
    'cta_label': ctaLabel,
    'is_active': isActive,
    'duration_seconds': durationSeconds,
  };

  factory AdItem.fromJson(Map<String, dynamic> json) {
    final rawType = (json['media_type'] ?? 'image')
        .toString()
        .trim()
        .toLowerCase();
    return AdItem(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      sponsorName: (json['sponsor_name'] ?? 'Sponsored').toString(),
      mediaType: rawType == 'video' ? AdMediaType.video : AdMediaType.image,
      mediaUrl: (json['media_url'] ?? '').toString(),
      actionUrl: (json['action_url'] ?? '').toString(),
      instagramUrl: (json['instagram_url'] ?? '').toString(),
      facebookUrl: (json['facebook_url'] ?? '').toString(),
      ctaLabel: (json['cta_label'] ?? '').toString(),
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      durationSeconds: json['duration_seconds'] is int
          ? json['duration_seconds'] as int
          : int.tryParse((json['duration_seconds'] ?? '').toString()),
    );
  }

  AdItem copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? sponsorName,
    AdMediaType? mediaType,
    String? mediaUrl,
    String? actionUrl,
    String? instagramUrl,
    String? facebookUrl,
    String? ctaLabel,
    bool? isActive,
    int? durationSeconds,
  }) => AdItem(
    id: id ?? this.id,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    sponsorName: sponsorName ?? this.sponsorName,
    mediaType: mediaType ?? this.mediaType,
    mediaUrl: mediaUrl ?? this.mediaUrl,
    actionUrl: actionUrl ?? this.actionUrl,
    instagramUrl: instagramUrl ?? this.instagramUrl,
    facebookUrl: facebookUrl ?? this.facebookUrl,
    ctaLabel: ctaLabel ?? this.ctaLabel,
    isActive: isActive ?? this.isActive,
    durationSeconds: durationSeconds ?? this.durationSeconds,
  );
}

enum SocialPlatform { facebook, instagram }

/// Cached Facebook / Instagram post displayed in the Samaj Social Feed.
class SocialPost {
  final String id;
  final SocialPlatform platform;
  final String caption;
  final String mediaType;
  final String mediaUrl;
  final String permalinkUrl;
  final String createdAt;

  const SocialPost({
    required this.id,
    required this.platform,
    this.caption = '',
    this.mediaType = 'image',
    this.mediaUrl = '',
    this.permalinkUrl = '',
    this.createdAt = '',
  });

  factory SocialPost.fromJson(Map<String, dynamic> json) {
    final rawPlat = (json['platform'] ?? 'facebook').toString().toLowerCase();
    return SocialPost(
      id: (json['id'] ?? '').toString(),
      platform: rawPlat == 'instagram'
          ? SocialPlatform.instagram
          : SocialPlatform.facebook,
      caption: (json['caption'] ?? '').toString(),
      mediaType: (json['media_type'] ?? 'image').toString(),
      mediaUrl: (json['media_url'] ?? '').toString(),
      permalinkUrl: (json['permalink_url'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

/// Admin / Chief Admin Meta Graph API configuration for Facebook & Instagram.
class SocialSettings {
  final String fbPageId;
  final String igAccountId;
  final bool hasToken;
  final String tokenPreview;
  final String fbPageUrl;
  final String igHandle;
  final bool autopostNotices;
  final bool autopostEvents;
  final String lastSyncAt;

  const SocialSettings({
    this.fbPageId = '',
    this.igAccountId = '',
    this.hasToken = false,
    this.tokenPreview = '',
    this.fbPageUrl = '',
    this.igHandle = 'slpsvapi.2007',
    this.autopostNotices = false,
    this.autopostEvents = false,
    this.lastSyncAt = '',
  });

  factory SocialSettings.fromJson(Map<String, dynamic> json) => SocialSettings(
    fbPageId: (json['fb_page_id'] ?? '').toString(),
    igAccountId: (json['ig_account_id'] ?? '').toString(),
    hasToken: json['has_token'] == true,
    tokenPreview: (json['token_preview'] ?? '').toString(),
    fbPageUrl: (json['fb_page_url'] ?? '').toString(),
    igHandle: (json['ig_handle'] ?? 'slpsvapi.2007').toString(),
    autopostNotices: json['autopost_notices'] == true,
    autopostEvents: json['autopost_events'] == true,
    lastSyncAt: (json['last_sync_at'] ?? '').toString(),
  );
}

/// Represents an event where the current user's QR code was scanned.
class AttendedEventItem {
  final String attendanceId;
  final String eventId;
  final String title;
  final String date;
  final String time;
  final String location;
  final String description;
  final String status;
  final String scannedAt;

  const AttendedEventItem({
    required this.attendanceId,
    required this.eventId,
    required this.title,
    this.date = '',
    this.time = '',
    this.location = '',
    this.description = '',
    this.status = '',
    this.scannedAt = '',
  });

  factory AttendedEventItem.fromJson(Map<String, dynamic> json) =>
      AttendedEventItem(
        attendanceId: (json['attendance_id'] ?? '').toString(),
        eventId: (json['event_id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        date: (json['date'] ?? '').toString(),
        time: (json['time'] ?? '').toString(),
        location: (json['location'] ?? '').toString(),
        description: (json['description'] ?? '').toString(),
        status: (json['status'] ?? '').toString(),
        scannedAt: (json['scanned_at'] ?? '').toString(),
      );
}
