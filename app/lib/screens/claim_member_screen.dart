import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/vedic_data.dart';
import '../models/member.dart';
import '../services/repo.dart';
import 'add_member_screen.dart';

class ClaimMemberScreen extends StatefulWidget {
  final Family family;
  const ClaimMemberScreen({super.key, required this.family});

  @override
  State<ClaimMemberScreen> createState() => _ClaimMemberScreenState();
}

class _ClaimMemberScreenState extends State<ClaimMemberScreen> {
  bool _busy = false;

  Future<void> _claim(Member m) async {
    setState(() => _busy = true);
    try {
      await context.read<Repo>().claimMember(widget.family.id, m);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Linked your account to ${m.name}')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not link: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    final months = monthsFor(widget.family.calendar);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Who are you in this family?')),
      body: StreamBuilder<List<Member>>(
        stream: repo.members(widget.family.id),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final members = snap.data!;
          final available = members
              .where((m) => m.linkedUid == null || m.linkedUid == repo.uid)
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Tap your name below so the family knows who is sending wishes on the Wish Board.',
                style: t.bodyMedium!.copyWith(color: AppColors.mutedText(context)),
              ),
              const SizedBox(height: 16),
              FutureBuilder<({String familyName, Member member})?>(
                future: repo.findMyProfileAcrossFamilies(
                    excludeFamilyId: widget.family.id),
                builder: (_, pf) {
                  final p = pf.data;
                  if (p == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FilledButton.icon(
                      icon: const Icon(Icons.copy_all),
                      label: Text(
                          'Copy my profile (${p.member.name}) from ${p.familyName}'),
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              try {
                                await repo.copyMemberToFamily(
                                    widget.family.id, p.member,
                                    linkAsMe: true);
                                if (context.mounted) Navigator.pop(context, true);
                              } finally {
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                    ),
                  );
                },
              ),
              if (available.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No unlinked member profiles yet. Tap below to add yourself!',
                    ),
                  ),
                ),
              ...available.map((m) {
                final isMe = m.linkedUid == repo.uid;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.saffron.withValues(alpha: 0.2),
                      child: Text(
                        m.name.isNotEmpty ? m.name[0] : '?',
                        style: const TextStyle(color: AppColors.saffron),
                      ),
                    ),
                    title: Text(m.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      nakshatraLabel(m.janmaNakshatra),
                      if (m.hinduMonth != null) months[m.hinduMonth!],
                      if (m.relation.isNotEmpty) m.relation,
                    ].join(' · ')),
                    trailing: isMe
                        ? const Chip(label: Text('You'))
                        : const Icon(Icons.chevron_right),
                    onTap: _busy ? null : () => _claim(m),
                  ),
                );
              }),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text("I'm not listed — add myself"),
                onPressed: _busy
                    ? null
                    : () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                AddMemberScreen(family: widget.family),
                          ),
                        );
                        if (context.mounted) Navigator.pop(context, false);
                      },
              ),
              TextButton(
                onPressed: _busy ? null : () => Navigator.pop(context, false),
                child: const Text('Skip for now'),
              ),
            ],
          );
        },
      ),
    );
  }
}
