import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../core/vedic_data.dart';
import '../models/member.dart';

class Family {
  final String id, name, inviteCode, ownerUid;
  final CalendarSystem calendar;
  final Map<String, dynamic>? location;
  final List<int> alertOffsets;
  final int memberAccountCount;
  Family(this.id, this.name, this.inviteCode, this.ownerUid, this.calendar,
      this.location, this.alertOffsets, this.memberAccountCount);

  factory Family.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final rawOffsets = m['alertOffsets'];
    final offsets = rawOffsets is List
        ? rawOffsets.map((e) => (e as num).toInt()).toList()
        : <int>[0, 1, 7, 30];
    final uids = m['memberUids'];
    return Family(
      d.id,
      m['name'] ?? 'My Family',
      m['inviteCode'] ?? '',
      m['ownerUid'] ?? '',
      m['calendar'] == 'amantaLunar'
          ? CalendarSystem.amantaLunar
          : CalendarSystem.tamilSolar,
      m['location'] != null ? Map<String, dynamic>.from(m['location']) : null,
      offsets,
      uids is List ? uids.length : 1,
    );
  }
}

class Wish {
  final String id, text, authorUid, authorName;
  final String? forMemberId, forMemberName;
  final DateTime? createdAt;
  Wish({
    required this.id,
    required this.text,
    required this.authorUid,
    required this.authorName,
    this.forMemberId,
    this.forMemberName,
    this.createdAt,
  });

  factory Wish.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Wish(
      id: d.id,
      text: m['text'] ?? '',
      authorUid: m['authorUid'] ?? '',
      authorName: m['authorName'] ?? 'Family member',
      forMemberId: m['forMemberId'],
      forMemberName: m['forMemberName'],
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class PlaceResult {
  final String name;
  final double lat, lon, tzOffsetHours;
  PlaceResult(this.name, this.lat, this.lon, this.tzOffsetHours);
}

class NakshatraResult {
  final int nakshatra;
  final int? pada;
  final String? rashi;
  final int? tamilMonth;
  final int? amantaMonth;
  NakshatraResult(this.nakshatra, this.pada, this.rashi,
      {this.tamilMonth, this.amantaMonth});
}

/// Single access point for Firebase. Kept deliberately thin.
class Repo {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final _fn = FirebaseFunctions.instanceFor(region: 'asia-south1');

  String get uid => _auth.currentUser!.uid;

  Stream<DocumentSnapshot<Map<String, dynamic>>> userDoc() =>
      _db.doc('users/$uid').snapshots();

  Future<void> ensureUser() async {
    final u = _auth.currentUser!;
    await _db.doc('users/$uid').set({
      'name': u.displayName ?? '',
      'email': u.email,
      'language': 'en',
    }, SetOptions(merge: true));
    await registerFcmToken();
  }

  Future<void> registerFcmToken() async {
    final fm = FirebaseMessaging.instance;
    await fm.requestPermission();
    final token = await fm.getToken();
    if (token != null) {
      await _db.doc('users/$uid').set({
        'fcmTokens': FieldValue.arrayUnion([token]),
      }, SetOptions(merge: true));
    }
    fm.onTokenRefresh.listen((t) => _db.doc('users/$uid').set({
          'fcmTokens': FieldValue.arrayUnion([t]),
        }, SetOptions(merge: true)));
  }

  // ---------- Families ----------
  String _code() {
    final r = Random.secure();
    return List.generate(6, (_) => r.nextInt(10)).join();
  }

  Future<String> createFamily(String name, PlaceResult home) async {
    final ref = _db.collection('families').doc();
    await ref.set({
      'name': name,
      'inviteCode': _code(),
      'ownerUid': uid,
      'memberUids': [uid],
      'calendar': CalendarSystem.tamilSolar.name,
      'alertOffsets': [0, 1, 7, 30],
      'location': {
        'name': home.name,
        'lat': home.lat,
        'lon': home.lon,
        'tz': home.tzOffsetHours,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.doc('users/$uid').set({
      'familyIds': FieldValue.arrayUnion([ref.id]),
    }, SetOptions(merge: true));

    // If the creator already has a linked profile in another family, copy it over.
    final myProfile = await findMyProfileAcrossFamilies(excludeFamilyId: ref.id);
    if (myProfile != null) {
      await copyMemberToFamily(ref.id, myProfile.member, linkAsMe: true);
    }
    return ref.id;
  }

  /// Joining is done server-side so users can't read other families' codes.
  Future<String> joinFamily(String code) async {
    final res = await _fn.httpsCallable('joinFamily').call({'code': code});
    return res.data['familyId'] as String;
  }

  Stream<Family> family(String id) =>
      _db.doc('families/$id').snapshots().map(Family.fromDoc);

  Future<void> setCalendar(String familyId, CalendarSystem c) =>
      _db.doc('families/$familyId').update({'calendar': c.name});

  Future<void> setAlertOffsets(String familyId, List<int> offsets) =>
      _db.doc('families/$familyId').update({'alertOffsets': offsets});

  // ---------- Members ----------
  CollectionReference<Map<String, dynamic>> _members(String familyId) =>
      _db.collection('families/$familyId/members');

  Stream<List<Member>> members(String familyId) => _members(familyId)
      .orderBy('name')
      .snapshots()
      .map((s) => s.docs.map(Member.fromDoc).toList());

  Future<void> saveMember(String familyId, Member m) {
    final data = m.toMap();
    if (m.id.isEmpty) {
      data['createdBy'] = uid;
      return _members(familyId).add(data);
    }
    return _members(familyId).doc(m.id).set(data);
  }

  Future<void> deleteMember(String familyId, String id) =>
      _members(familyId).doc(id).delete();

  /// Links the current signed-in user to an existing family member profile
  /// and sets their display name for the Wish Board.
  Future<void> claimMember(String familyId, Member member) async {
    final prev = await _members(familyId)
        .where('linkedUid', isEqualTo: uid)
        .get();
    final batch = _db.batch();
    for (final d in prev.docs) {
      if (d.id != member.id) {
        batch.update(d.reference, {'linkedUid': FieldValue.delete()});
      }
    }
    batch.update(_members(familyId).doc(member.id), {'linkedUid': uid});
    batch.set(_db.doc('users/$uid'), {'name': member.name}, SetOptions(merge: true));
    await batch.commit();
  }

  Future<({String familyName, Member member})?> findMyProfileAcrossFamilies(
      {String? excludeFamilyId}) async {
    final userSnap = await _db.doc('users/$uid').get();
    final fids = List<String>.from(userSnap.data()?['familyIds'] ?? [])
        .where((id) => id != excludeFamilyId);
    for (final fid in fids) {
      final q = await _members(fid)
          .where('linkedUid', isEqualTo: uid)
          .limit(1)
          .get();
      if (q.docs.isNotEmpty) {
        final fSnap = await _db.doc('families/$fid').get();
        return (
          familyName: (fSnap.data()?['name'] as String?) ?? 'Other Family',
          member: Member.fromDoc(q.docs.first),
        );
      }
    }
    return null;
  }

  Future<List<({String familyName, Member member})>> otherFamilyMembers(
      String currentFamilyId) async {
    final userSnap = await _db.doc('users/$uid').get();
    final fids = List<String>.from(userSnap.data()?['familyIds'] ?? [])
        .where((id) => id != currentFamilyId);
    final out = <({String familyName, Member member})>[];
    for (final fid in fids) {
      final fSnap = await _db.doc('families/$fid').get();
      final fName = (fSnap.data()?['name'] as String?) ?? 'Other Family';
      final mSnap = await _members(fid).orderBy('name').get();
      for (final d in mSnap.docs) {
        out.add((familyName: fName, member: Member.fromDoc(d)));
      }
    }
    return out;
  }

  Future<void> copyMemberToFamily(String targetFamilyId, Member src,
      {bool linkAsMe = false}) async {
    final copy = Member(
      id: '',
      name: src.name,
      relation: linkAsMe ? 'Self' : src.relation,
      inputMode: src.inputMode,
      janmaNakshatra: src.janmaNakshatra,
      gotram: src.gotram,
      hinduMonth: src.hinduMonth,
      pada: src.pada,
      rashi: src.rashi,
      dob: src.dob,
      birthPlace: src.birthPlace,
      linkedUid: linkAsMe ? uid : null,
      createdBy: uid,
      thithi: src.thithi,
      thithiMonth: src.thithiMonth,
      isDeceased: src.isDeceased,
    );
    await saveMember(targetFamilyId, copy);
    if (linkAsMe) {
      await _db.doc('users/$uid').set({'name': src.name}, SetOptions(merge: true));
    }
  }

  // ---------- Wish board ----------
  CollectionReference<Map<String, dynamic>> _wishes(String familyId) =>
      _db.collection('families/$familyId/wishes');

  Stream<List<Wish>> wishes(String familyId) => _wishes(familyId)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(Wish.fromDoc).toList());

  Future<void> postWish(String familyId, String text,
      {Member? forMember}) async {
    final u = _auth.currentUser!;
    var name = (u.displayName ?? '').trim();
    if (name.isEmpty) {
      final doc = await _db.doc('users/$uid').get();
      name = (doc.data()?['name'] as String? ?? '').trim();
    }
    await _wishes(familyId).add({
      'text': text.trim(),
      'authorUid': uid,
      'authorName': name.isEmpty ? 'Family member' : name,
      'forMemberId': forMember?.id,
      'forMemberName': forMember?.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteWish(String familyId, String id) =>
      _wishes(familyId).doc(id).delete();

  Future<void> setDisplayName(String name) =>
      _db.doc('users/$uid').set({'name': name.trim()}, SetOptions(merge: true));

  Future<bool> hasSeenGuide() async {
    final doc = await _db.doc('users/$uid').get();
    return doc.data()?['seenGuide'] == true;
  }

  Future<void> markGuideSeen() =>
      _db.doc('users/$uid').set({'seenGuide': true}, SetOptions(merge: true));

  // ---------- Leave / delete ----------
  Future<void> leaveFamily(String familyId) async {
    await _fn.httpsCallable('leaveFamily').call({'familyId': familyId});
  }

  Future<void> deleteAccount() async {
    await _fn.httpsCallable('deleteAccount').call();
    await _auth.signOut();
  }

  Future<void> signOut() => _auth.signOut();

  // ---------- Cloud Functions ----------
  Future<List<PlaceResult>> searchPlaces(String query) async {
    final res = await _fn.httpsCallable('searchPlaces').call({'query': query});
    return (res.data['results'] as List)
        .map((e) => PlaceResult(e['name'], (e['lat'] as num).toDouble(),
            (e['lon'] as num).toDouble(), (e['tz'] as num).toDouble()))
        .toList();
  }

  Future<NakshatraResult> resolveNakshatra(DateTime dob, PlaceResult p) async {
    final res = await _fn.httpsCallable('resolveNakshatra').call({
      'year': dob.year,
      'month': dob.month,
      'day': dob.day,
      'hour': dob.hour,
      'minute': dob.minute,
      'lat': p.lat,
      'lon': p.lon,
      'tz': p.tzOffsetHours,
    });
    final d = res.data;
    return NakshatraResult(
      d['nakshatra'] as int,
      d['pada'] as int?,
      d['rashi'] as String?,
      tamilMonth: d['tamilMonth'] as int?,
      amantaMonth: d['amantaMonth'] as int?,
    );
  }

  Stream<Map<String, dynamic>?> todayPanchang(String familyId) => _db
      .doc('families/$familyId/daily/today')
      .snapshots()
      .map((s) => s.data());
}
