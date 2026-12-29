import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:first_app/models/dashboard_models.dart';
import 'package:first_app/models/member.dart';
import 'package:first_app/services/repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Repository.instance.logout();
  });

  test('generateNextFamilyMemberId produces S<headNum><A/B/C> IDs', () {
    final repo = Repository.instance;
    final first = repo.generateNextFamilyMemberId('SLPS-2026-1528');
    expect(first, 'S1528A');

    final second = repo.generateNextFamilyMemberId('SLPS-2026-1001');
    expect(second, 'S1001A');

    final third = repo.generateNextFamilyMemberId('SLPS001');
    expect(third, 'S001A');
  });

  test('generateNextMemberId starts at SLPS577 and resolveQrIdentity supports SLPS001 & QR_SLPS_001', () async {
    final repo = Repository.instance;
    expect(repo.generateNextMemberId(), 'SLPS577');

    final m = Member(
      id: 'SLPS001',
      firstName: 'Nanubhai',
      lastName: 'Bambhrolia',
      phone: '+91 8980500088',
      email: 'nanu@example.com',
      dateOfBirth: '01-01-1980',
      gender: 'Male',
    );
    await repo.setLoggedInUser(m);

    expect(repo.resolveQrIdentity('SLPS001')?.member?.id, 'SLPS001');
    expect(repo.resolveQrIdentity('QR_SLPS_001')?.member?.id, 'SLPS001');
    expect(
      repo.resolveQrIdentity('SLPS-MEMBER:SLPS001:Nanubhai Bambhrolia:')?.member?.id,
      'SLPS001',
    );
  });

  test('Family member session isolates admin role and sets actor label', () async {
    final head = Member(
      id: 'SLPS-2026-1528',
      firstName: 'Ramesh',
      lastName: 'Patel',
      phone: '+91 9825012345',
      email: 'ramesh@example.com',
      dateOfBirth: '01-11-2006',
      gender: 'Male',
      role: 'Admin',
    );
    final fam = FamilyMember(
      id: 'S1528A',
      name: 'Meena Patel',
      relation: 'Wife',
      dob: '15-05-1985',
      headMemberId: 'SLPS-2026-1528',
      headMemberName: 'Ramesh Patel',
    );

    await Repository.instance.setLoggedInFamilyMember(fam, head);

    expect(Repository.instance.isFamilyMemberSession, isTrue);
    expect(Repository.instance.isUserAdmin, isFalse);
    expect(Repository.instance.isUserCommittee, isFalse);
    expect(Repository.instance.activeActorId, 'S1528A');
    expect(Repository.instance.activeActorLabel, contains('S1528A'));
    expect(Repository.instance.activeActorLabel, contains('SLPS-2026-1528'));

    await Repository.instance.logout();
    expect(Repository.instance.isFamilyMemberSession, isFalse);
  });

  test('Listings serialize listed_by_family_id alongside owner_member_id', () {
    final biz = BusinessItem(
      id: 'BIZ-1',
      name: 'Patel Traders',
      holderName: 'Meena Patel',
      category: 'Retail & Trading',
      phone: '9825012345',
      email: 'biz@example.com',
      address: 'Vapi',
      city: 'Vapi',
      ownerMemberId: 'SLPS-2026-1528',
      listedByFamilyId: 'S1528A',
    );
    final bizRoundTrip = BusinessItem.fromJson(biz.toJson());
    expect(bizRoundTrip.ownerMemberId, 'SLPS-2026-1528');
    expect(bizRoundTrip.listedByFamilyId, 'S1528A');

    final job = JobProfile(
      id: 'JOB-1',
      name: 'Karan Patel',
      phone: '9825012345',
      email: 'karan@example.com',
      qualification: 'B.Tech',
      occupation: 'Engineer',
      skills: ['Flutter'],
      experience: '2 Years',
      company: 'Tech',
      position: 'Developer',
      location: 'Vapi',
      salary: 600000,
      ownerMemberId: 'SLPS-2026-1528',
      listedByFamilyId: 'S1528B',
    );
    final jobRoundTrip = JobProfile.fromJson(job.toJson());
    expect(jobRoundTrip.ownerMemberId, 'SLPS-2026-1528');
    expect(jobRoundTrip.listedByFamilyId, 'S1528B');
  });
}
