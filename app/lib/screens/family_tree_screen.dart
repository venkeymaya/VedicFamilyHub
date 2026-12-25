import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/vedic_data.dart';
import '../models/member.dart';
import '../services/repo.dart';
import 'add_member_screen.dart';

/// One node of the tree: a person plus their (optional) spouse and children.
class TreeUnit {
  final Member person;
  final Member? spouse;
  final List<TreeUnit> children;
  TreeUnit(this.person, this.spouse, this.children);
}

/// Builds a forest from parentId / spouseId links. Cycle-safe: every member is
/// placed at most once; anyone unreachable from a root becomes a root.
List<TreeUnit> buildTree(List<Member> members) {
  final byId = {for (final m in members) m.id: m};
  final used = <String>{};

  // Pair spouses (either side may hold the link).
  final spouseOf = <String, String>{};
  for (final m in members) {
    final s = m.spouseId;
    if (s != null && byId.containsKey(s) && s != m.id) {
      spouseOf.putIfAbsent(m.id, () => s);
      spouseOf.putIfAbsent(s, () => m.id);
    }
  }

  // Inherit parentId across siblingId links so brothers/sisters appear together.
  final parentOf = <String, String>{};
  for (final m in members) {
    if (m.parentId != null && byId.containsKey(m.parentId)) {
      parentOf[m.id] = m.parentId!;
    }
  }
  for (var pass = 0; pass < members.length; pass++) {
    for (final m in members) {
      final sib = m.siblingId;
      if (sib != null && byId.containsKey(sib)) {
        if (!parentOf.containsKey(m.id) && parentOf.containsKey(sib)) {
          parentOf[m.id] = parentOf[sib]!;
        } else if (parentOf.containsKey(m.id) && !parentOf.containsKey(sib)) {
          parentOf[sib] = parentOf[m.id]!;
        }
      }
    }
  }

  List<Member> childrenOf(Member a, Member? b) => members
      .where((c) =>
          parentOf[c.id] != null &&
          (parentOf[c.id] == a.id || parentOf[c.id] == b?.id))
      .toList();

  TreeUnit? build(Member m) {
    if (used.contains(m.id)) return null;
    used.add(m.id);
    Member? sp;
    final sid = spouseOf[m.id];
    if (sid != null && !used.contains(sid)) {
      sp = byId[sid];
      used.add(sid);
    }
    final kids = <TreeUnit>[];
    for (final c in childrenOf(m, sp)) {
      final u = build(c);
      if (u != null) kids.add(u);
    }
    return TreeUnit(m, sp, kids);
  }

  bool isRoot(Member m) {
    if (parentOf.containsKey(m.id)) return false;
    // A spouse who married in (no parent) is absorbed by their partner.
    final sid = spouseOf[m.id];
    if (sid != null && parentOf.containsKey(sid)) return false;
    return true;
  }

  final roots = <TreeUnit>[];
  for (final m in members.where(isRoot)) {
    final u = build(m);
    if (u != null) roots.add(u);
  }
  // Anything left over (e.g. a parent cycle) becomes its own root.
  for (final m in members) {
    final u = build(m);
    if (u != null) roots.add(u);
  }
  return roots;
}

class FamilyTreeScreen extends StatelessWidget {
  final Family family;
  const FamilyTreeScreen({super.key, required this.family});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    return Scaffold(
      appBar: AppBar(title: Text('${family.name} · Family Tree')),
      body: StreamBuilder<List<Member>>(
        stream: repo.members(family.id),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final members = snap.data!;
          if (members.isEmpty) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                  'Add family members first. Then choose each person\'s parent and spouse to grow the tree.',
                  textAlign: TextAlign.center),
            ));
          }
          final roots = buildTree(members);
          return InteractiveViewer(
            constrained: false,
            minScale: 0.5,
            maxScale: 2,
            boundaryMargin: const EdgeInsets.all(200),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final r in roots)
                    Padding(
                      padding: const EdgeInsets.only(right: 32),
                      child: _UnitView(unit: r, family: family),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _UnitView extends StatelessWidget {
  final TreeUnit unit;
  final Family family;
  const _UnitView({required this.unit, required this.family});

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        _PersonCard(member: unit.person, family: family),
        if (unit.spouse != null) ...[
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Icon(Icons.favorite, size: 16, color: AppColors.kumkum),
          ),
          _PersonCard(member: unit.spouse!, family: family),
        ],
      ]),
      if (unit.children.isNotEmpty) ...[
        Container(width: 2, height: 18, color: AppColors.gold.withValues(alpha: 0.5)),
        IntrinsicWidth(
          child: Column(children: [
            Container(
                height: 2,
                color: unit.children.length > 1
                    ? AppColors.gold.withValues(alpha: 0.5)
                    : Colors.transparent),
          ]),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in unit.children)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 2,
                      height: 14,
                      color: AppColors.gold.withValues(alpha: 0.5)),
                  _UnitView(unit: c, family: family),
                ]),
              ),
          ],
        ),
      ],
    ]);
  }
}

class _PersonCard extends StatelessWidget {
  final Member member;
  final Family family;
  const _PersonCard({required this.member, required this.family});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AddMemberScreen(family: family, existing: member)),
      ),
      child: Container(
        width: 130,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.saffron.withValues(alpha: 0.2),
            child: Text(member.name.isNotEmpty ? member.name[0] : '?',
                style: const TextStyle(
                    color: AppColors.saffron, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 6),
          Text(member.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(
              member.isDeceased
                  ? '🙏 ${member.thithi != null ? tithiLabel(member.thithi!) : 'In memory'}'
                  : nakshatraLabel(member.janmaNakshatra),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 11)),
          if (member.relation.isNotEmpty)
            Text(member.relation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.gold, fontSize: 11)),
        ]),
      ),
    );
  }
}
