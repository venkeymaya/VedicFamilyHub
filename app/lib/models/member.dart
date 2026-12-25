import 'package:cloud_firestore/cloud_firestore.dart';

enum InputMode { manual, auto }

class BirthPlace {
  final String name;
  final double lat, lon;
  final double tzOffsetHours;
  const BirthPlace(this.name, this.lat, this.lon, this.tzOffsetHours);

  Map<String, dynamic> toMap() =>
      {'name': name, 'lat': lat, 'lon': lon, 'tz': tzOffsetHours};
  factory BirthPlace.fromMap(Map<String, dynamic> m) => BirthPlace(
      m['name'], (m['lat'] as num).toDouble(), (m['lon'] as num).toDouble(),
      (m['tz'] as num).toDouble());
}

class Member {
  final String id;
  final String name;
  final String relation;
  final String? parentId;
  final String? spouseId;
  final String? gotram;
  final InputMode inputMode;
  final int? hinduMonth; // index into the family's calendar months
  final int janmaNakshatra; // 0..26
  final int? pada;
  final String? rashi;
  final DateTime? dob; // local birth date-time
  final BirthPlace? birthPlace;
  final String? linkedUid;
  final int? thithi; // 0..29 (0..14 Shukla, 15..29 Krishna)
  final int? thithiMonth; // 0..11
  final bool isDeceased;
  final String? siblingId;
  final String? createdBy;

  const Member({
    required this.id,
    required this.name,
    required this.relation,
    required this.inputMode,
    required this.janmaNakshatra,
    this.parentId,
    this.spouseId,
    this.gotram,
    this.hinduMonth,
    this.pada,
    this.rashi,
    this.dob,
    this.birthPlace,
    this.linkedUid,
    this.thithi,
    this.thithiMonth,
    this.isDeceased = false,
    this.siblingId,
    this.createdBy,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'relation': relation,
        'parentId': parentId,
        'spouseId': spouseId,
        'siblingId': siblingId,
        'gotram': gotram,
        'inputMode': inputMode.name,
        'hinduMonth': hinduMonth,
        'janmaNakshatra': janmaNakshatra,
        'pada': pada,
        'rashi': rashi,
        'dob': dob?.toIso8601String(),
        'birthPlace': birthPlace?.toMap(),
        if (linkedUid != null) 'linkedUid': linkedUid,
        if (createdBy != null) 'createdBy': createdBy,
        'thithi': thithi,
        'thithiMonth': thithiMonth,
        'isDeceased': isDeceased,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory Member.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data()!;
    return Member(
      id: d.id,
      name: m['name'] ?? '',
      relation: m['relation'] ?? '',
      parentId: m['parentId'],
      spouseId: m['spouseId'],
      siblingId: m['siblingId'],
      gotram: m['gotram'],
      inputMode: m['inputMode'] == 'auto' ? InputMode.auto : InputMode.manual,
      hinduMonth: m['hinduMonth'],
      janmaNakshatra: m['janmaNakshatra'] ?? 0,
      pada: m['pada'],
      rashi: m['rashi'],
      dob: m['dob'] != null ? DateTime.tryParse(m['dob']) : null,
      birthPlace: m['birthPlace'] != null
          ? BirthPlace.fromMap(Map<String, dynamic>.from(m['birthPlace']))
          : null,
      linkedUid: m['linkedUid'],
      createdBy: m['createdBy'],
      thithi: m['thithi'],
      thithiMonth: m['thithiMonth'],
      isDeceased: m['isDeceased'] == true,
    );
  }
}
