import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../core/vedic_data.dart';
import '../models/member.dart';
import '../services/repo.dart';
import 'add_member_screen.dart';
import 'claim_member_screen.dart';
import 'family_setup_screen.dart';
import 'family_tree_screen.dart';
import 'how_to_use_screen.dart';
import 'slokas_screen.dart';
import 'wish_board_screen.dart';

class HomeScreen extends StatefulWidget {
  final List<String> familyIds;
  const HomeScreen({super.key, required this.familyIds});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late String _activeFamilyId = widget.familyIds.first;
  final Set<String> _dismissedClaim = {};

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.familyIds.contains(_activeFamilyId) &&
        widget.familyIds.isNotEmpty) {
      _activeFamilyId = widget.familyIds.first;
    }
  }

  @override
  void initState() {
    super.initState();
    _maybeShowGuide();
    FirebaseMessaging.onMessage.listen((m) {
      final n = m.notification;
      if (n != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: AppColors.kumkum,
          content: Text('${n.title ?? ''}\n${n.body ?? ''}'),
        ));
      }
    });
  }

  Future<void> _maybeShowGuide() async {
    final repo = context.read<Repo>();
    final seen = await repo.hasSeenGuide();
    if (!seen && mounted) {
      await repo.markGuideSeen();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => const HowToUseScreen(isFirstTime: true)),
      );
    }
  }

  void _shareInvite(Family family) {
    Share.share(
      'Join our "${family.name}" group on Vedic Family Hub! 🪔\n\n'
      '1. Install the app: https://play.google.com/store/apps/details?id=com.vedicfamilyhub.vedic_family_hub\n'
      '2. Tap "Join an existing family" and enter invite code: ${family.inviteCode}',
      subject: 'Join ${family.name} on Vedic Family Hub',
    );
  }

  List<ScheduleDay> _buildSchedule45(
      Family family, Map<String, dynamic>? panchang) {
    final raw = panchang?['schedule45'];
    if (raw is List && raw.isNotEmpty) {
      return [
        for (var i = 0; i < raw.length; i++)
          ScheduleDay.fromMap(Map<String, dynamic>.from(raw[i]), i),
      ];
    }
    final loc = family.location;
    return generateSchedule(
      days: 45,
      lat: (loc?['lat'] as num?)?.toDouble() ?? 13.0827,
      lon: (loc?['lon'] as num?)?.toDouble() ?? 80.2707,
      tzHours: (loc?['tz'] as num?)?.toDouble() ?? 5.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    return StreamBuilder<Family>(
      stream: repo.family(_activeFamilyId),
      builder: (context, fs) {
        if (!fs.hasData) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        final family = fs.data!;
        return Scaffold(
          appBar: AppBar(
            title: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _showFamilySwitcher(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        family.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.keyboard_arrow_down,
                        color: AppColors.gold),
                  ],
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Share invite',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => _shareInvite(family),
              ),
              IconButton(
                tooltip: 'How to use',
                icon: const Icon(Icons.help_outline),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HowToUseScreen()),
                ),
              ),
              IconButton(
                tooltip: 'Switch / Add Family',
                icon: Badge(
                  isLabelVisible: widget.familyIds.length > 1,
                  label: Text('${widget.familyIds.length}'),
                  child: const Icon(Icons.groups_outlined),
                ),
                onPressed: () => _showFamilySwitcher(context),
              ),
              IconButton(
                tooltip: 'Family & Alert Settings',
                icon: const Icon(Icons.tune),
                onPressed: () => _settings(context, family),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppColors.saffron,
            foregroundColor: Colors.black,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Add member'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => AddMemberScreen(family: family)),
            ),
          ),
          body: StreamBuilder<List<Member>>(
            stream: repo.members(family.id),
            builder: (context, ms) {
              final members = ms.data ?? [];
              return StreamBuilder<Map<String, dynamic>?>(
                stream: repo.todayPanchang(family.id),
                builder: (context, ps) {
                  final schedule45 = _buildSchedule45(family, ps.data);
                  final today = schedule45.first;
                  final upcoming30 =
                      _computeUpcoming30(members, schedule45, family.calendar);
                  final needsClaim = members.isNotEmpty &&
                      !members.any((m) => m.linkedUid == repo.uid) &&
                      !_dismissedClaim.contains(family.id);

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                    children: [
                      if (needsClaim) ...[
                        Card(
                          color: AppColors.saffron.withValues(alpha: 0.14),
                          child: ListTile(
                            leading: const Icon(Icons.person_pin_outlined,
                                color: AppColors.saffron),
                            title: const Text('Who are you in this family?',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: const Text(
                                'Tap to link your login to your member profile.'),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () => setState(
                                  () => _dismissedClaim.add(family.id)),
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ClaimMemberScreen(family: family)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _TodayCard(
                        today: today,
                        family: family,
                        gotram: members
                                .where((m) =>
                                    m.linkedUid == repo.uid &&
                                    (m.gotram ?? '').isNotEmpty)
                                .firstOrNull
                                ?.gotram ??
                            members
                                .where((m) => (m.gotram ?? '').isNotEmpty)
                                .firstOrNull
                                ?.gotram,
                        onOpen45DayCalendar: () =>
                            _show45DayCalendar(context, family, schedule45),
                      ),
                      const SizedBox(height: 14),
                      Row(children: [
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.account_tree_outlined,
                            label: 'Family Tree',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      FamilyTreeScreen(family: family)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.celebration_outlined,
                            label: 'Wish Board',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      WishBoardScreen(family: family)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAction(
                            icon: Icons.auto_stories_outlined,
                            label: 'Slokas',
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const SlokasListScreen()),
                            ),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      _Upcoming30Section(
                        items: upcoming30,
                        family: family,
                      ),
                      if (widget.familyIds.length > 1) ...[
                        const SizedBox(height: 16),
                        _OtherFamiliesUpcoming(
                          otherFamilyIds: widget.familyIds
                              .where((id) => id != family.id)
                              .toList(),
                          schedule45: schedule45,
                          onSelectFamily: (id) =>
                              setState(() => _activeFamilyId = id),
                        ),
                      ],
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Family Directory (${members.length})',
                              style: Theme.of(context).textTheme.titleMedium),
                          TextButton.icon(
                            icon: const Icon(Icons.calendar_month, size: 18),
                            label: const Text('45-Day Stars'),
                            onPressed: () =>
                                _show45DayCalendar(context, family, schedule45),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (members.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(
                            child: Text(
                              'Add your family members to see upcoming Star Birthdays for the next 30 days.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ...members.map((m) {
                            final curM = family.calendar ==
                                    CalendarSystem.amantaLunar
                                ? today.amantaMonth
                                : today.tamilMonth;
                            final dt = DateTime.tryParse(today.date);
                            final isStarBday = !m.isDeceased &&
                                today.nakshatra == m.janmaNakshatra &&
                                m.hinduMonth == curM;
                            final isDobBday = !m.isDeceased &&
                                m.dob != null &&
                                dt != null &&
                                m.dob!.month == dt.month &&
                                m.dob!.day == dt.day;
                            return _MemberTile(
                              member: m,
                              family: family,
                              isMe: m.linkedUid == repo.uid,
                              isBirthday: isStarBday || isDobBday,
                            );
                          }),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  List<_UpcomingEvent> _computeUpcoming30(
    List<Member> members,
    List<ScheduleDay> schedule45,
    CalendarSystem cal,
  ) {
    final out = <_UpcomingEvent>[];
    final days30 = schedule45.take(30);
    for (final d in days30) {
      final mIdx =
          cal == CalendarSystem.amantaLunar ? d.amantaMonth : d.tamilMonth;
      final dt = DateTime.tryParse(d.date);
      for (final m in members) {
        if (!m.isDeceased &&
            m.janmaNakshatra == d.nakshatra &&
            m.hinduMonth == mIdx) {
          out.add(_UpcomingEvent(
              member: m, day: d, monthIndex: mIdx, kind: _EventKind.star));
        }
        if (!m.isDeceased &&
            m.dob != null &&
            dt != null &&
            m.dob!.month == dt.month &&
            m.dob!.day == dt.day) {
          out.add(_UpcomingEvent(
              member: m, day: d, monthIndex: mIdx, kind: _EventKind.dob));
        }
        if (m.thithi != null &&
            m.thithi == d.tithi &&
            (m.thithiMonth ?? m.hinduMonth) == mIdx) {
          out.add(_UpcomingEvent(
              member: m, day: d, monthIndex: mIdx, kind: _EventKind.thithi));
        }
      }
    }
    return out;
  }

  void _showFamilySwitcher(BuildContext context) {
    final repo = context.read<Repo>();
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your Families',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              const Text(
                'Each family group has its own member list, invite code, and group wish alerts.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (final fid in widget.familyIds)
                StreamBuilder<Family>(
                  stream: repo.family(fid),
                  builder: (_, snap) {
                    final f = snap.data;
                    final selected = fid == _activeFamilyId;
                    return ListTile(
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected ? AppColors.saffron : AppColors.muted,
                      ),
                      title: Text(f?.name ?? 'Loading…'),
                      subtitle: f != null
                          ? Text('Invite code: ${f.inviteCode}')
                          : null,
                      onTap: () {
                        setState(() => _activeFamilyId = fid);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              const Divider(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Create or Join Another Family'),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    final newId = await Navigator.push<String>(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            const FamilySetupScreen(popOnComplete: true),
                      ),
                    );
                    if (newId != null && mounted) {
                      setState(() => _activeFamilyId = newId);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _show45DayCalendar(
      BuildContext context, Family family, List<ScheduleDay> schedule45) {
    final months = monthsFor(family.calendar);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.92,
        builder: (_, ctrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Next 45 Days Nakshatra Calendar',
                            style: Theme.of(context).textTheme.titleMedium),
                        Text(
                          '${family.location?['name'] ?? 'Tamil Nadu'} · Prevailing star of the day',
                          style: const TextStyle(
                              color: AppColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView.separated(
                controller: ctrl,
                itemCount: schedule45.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (_, i) {
                  final d = schedule45[i];
                  final dt = DateTime.tryParse(d.date);
                  final niceDate = dt != null
                      ? DateFormat('EEE, d MMM yyyy').format(dt)
                      : d.date;
                  final mIdx = family.calendar == CalendarSystem.amantaLunar
                      ? d.amantaMonth
                      : d.tamilMonth;
                  return ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 16,
                      backgroundColor: i == 0
                          ? AppColors.saffron
                          : AppColors.saffron.withValues(alpha: 0.15),
                      child: Text(
                        i == 0 ? 'Now' : '+$i',
                        style: TextStyle(
                          fontSize: 11,
                          color: i == 0 ? Colors.black : AppColors.saffron,
                        ),
                      ),
                    ),
                    title: Text(nakshatraLabel(d.nakshatra),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('$niceDate · ${months[mIdx]}'),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _editName(BuildContext context) async {
    final repo = context.read<Repo>();
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your display name'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Lakshmi'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await repo.setDisplayName(name);
    }
  }

  void _settings(BuildContext context, Family family) {
    final repo = context.read<Repo>();
    var selectedOffsets = Set<int>.from(family.alertOffsets);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg(context),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final themeCtrl = context.watch<ThemeController>();
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Text('${family.name} — Settings',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Joined accounts: ${family.memberAccountCount}',
                  style: TextStyle(
                      color: AppColors.mutedText(context), fontSize: 13),
                ),
                const SizedBox(height: 14),
                const Text('Family Invite Code (share to join this group)',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
                Row(children: [
                  Text(family.inviteCode,
                      style: const TextStyle(
                          fontSize: 30,
                          letterSpacing: 8,
                          fontWeight: FontWeight.bold,
                          color: AppColors.gold)),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: family.inviteCode));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Invite code copied!')),
                      );
                    },
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _shareInvite(family),
                    icon: const Icon(Icons.share, size: 18),
                    label: const Text('Share'),
                  ),
                ]),
                const SizedBox(height: 16),
                const Text(
                  'Group Wish Alerts (sent to everyone in this family)',
                  style: TextStyle(color: AppColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final opt in alertOffsetOptions)
                      FilterChip(
                        label: Text(opt.label),
                        selected: selectedOffsets.contains(opt.days),
                        selectedColor: AppColors.saffron.withValues(alpha: 0.3),
                        onSelected: (on) {
                          setSheetState(() {
                            if (on) {
                              selectedOffsets.add(opt.days);
                            } else if (selectedOffsets.length > 1) {
                              selectedOffsets.remove(opt.days);
                            }
                          });
                          final sorted = selectedOffsets.toList()..sort();
                          repo.setAlertOffsets(family.id, sorted);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text('Calendar System',
                    style: TextStyle(color: AppColors.muted, fontSize: 13)),
                const SizedBox(height: 8),
                SegmentedButton<CalendarSystem>(
                  segments: const [
                    ButtonSegment(
                        value: CalendarSystem.tamilSolar,
                        label: Text('Tamil Solar')),
                    ButtonSegment(
                        value: CalendarSystem.amantaLunar,
                        label: Text('Lunar (Amanta)')),
                  ],
                  selected: {family.calendar},
                  onSelectionChanged: (s) {
                    repo.setCalendar(family.id, s.first);
                    Navigator.pop(ctx);
                  },
                ),
                const Divider(height: 28),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(themeCtrl.value == ThemeMode.dark
                      ? Icons.dark_mode_outlined
                      : Icons.light_mode_outlined),
                  title: const Text('Dark Theme'),
                  subtitle: Text(themeCtrl.value == ThemeMode.dark
                      ? 'Sacred Dark mode'
                      : 'Warm Light mode'),
                  value: themeCtrl.value == ThemeMode.dark,
                  onChanged: (_) => themeCtrl.toggle(),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.person_pin_outlined),
                  title: const Text('Who am I in this family?'),
                  subtitle: const Text('Link your account to your profile'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => ClaimMemberScreen(family: family)),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.help_outline),
                  title: const Text('How to use'),
                  subtitle: const Text('Quick guide to all features'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const HowToUseScreen()),
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('My display name'),
                  subtitle: const Text('Shown on your wishes'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _editName(context);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout),
                  title: const Text('Leave this family'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (await _confirm(context, 'Leave ${family.name}?',
                        'You will stop receiving its alerts. You can rejoin with the invite code.')) {
                      try {
                        await repo.leaveFamily(family.id);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Could not leave: $e')));
                        }
                      }
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.power_settings_new),
                  title: const Text('Sign out'),
                  onTap: () {
                    Navigator.pop(ctx);
                    repo.signOut();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      const Icon(Icons.delete_forever, color: Colors.redAccent),
                  title: const Text('Delete my account',
                      style: TextStyle(color: Colors.redAccent)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (await _confirm(context, 'Delete your account?',
                        'This permanently deletes your account and removes you from all families. Members you added stay in the family.')) {
                      try {
                        await repo.deleteAccount();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Could not delete: $e')));
                        }
                      }
                    }
                  },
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

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.cardBg(context),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.25)),
        ),
        child: Column(children: [
          Icon(icon, color: AppColors.saffron, size: 28),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

class _OtherFamiliesUpcoming extends StatelessWidget {
  final List<String> otherFamilyIds;
  final List<ScheduleDay> schedule45;
  final ValueChanged<String> onSelectFamily;
  const _OtherFamiliesUpcoming({
    required this.otherFamilyIds,
    required this.schedule45,
    required this.onSelectFamily,
  });

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    final days30 = schedule45.take(30).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('From Your Other Families (Next 30 Days)',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final fid in otherFamilyIds)
          StreamBuilder<Family>(
            stream: repo.family(fid),
            builder: (_, fs) {
              final f = fs.data;
              if (f == null) return const SizedBox.shrink();
              return StreamBuilder<List<Member>>(
                stream: repo.members(fid),
                builder: (_, ms) {
                  final members = ms.data ?? [];
                  final events = <({Member m, ScheduleDay d, String kind})>[];
                  for (final d in days30) {
                    final mIdx = f.calendar == CalendarSystem.amantaLunar
                        ? d.amantaMonth
                        : d.tamilMonth;
                    final dt = DateTime.tryParse(d.date);
                    for (final m in members) {
                      if (!m.isDeceased &&
                          m.janmaNakshatra == d.nakshatra &&
                          m.hinduMonth == mIdx) {
                        events.add((m: m, d: d, kind: '🪔 Star'));
                      }
                      if (!m.isDeceased &&
                          m.dob != null &&
                          dt != null &&
                          m.dob!.month == dt.month &&
                          m.dob!.day == dt.day) {
                        events.add((m: m, d: d, kind: '🎂 DOB'));
                      }
                      if (m.thithi != null &&
                          m.thithi == d.tithi &&
                          (m.thithiMonth ?? m.hinduMonth) == mIdx) {
                        events.add((m: m, d: d, kind: '🕉️ Thithi'));
                      }
                    }
                  }
                  if (events.isEmpty) return const SizedBox.shrink();
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      children: [
                        for (final e in events)
                          ListTile(
                            dense: true,
                            title: Text('${e.m.name} (${f.name})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text('${e.kind} · ${e.d.date}'),
                            trailing: Text(
                              e.d.offsetDays == 0
                                  ? 'TODAY'
                                  : 'In ${e.d.offsetDays}d',
                              style: const TextStyle(
                                  color: AppColors.saffron,
                                  fontWeight: FontWeight.bold),
                            ),
                            onTap: () => onSelectFamily(fid),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
      ],
    );
  }
}

enum _EventKind { star, dob, thithi }

class _UpcomingEvent {
  final Member member;
  final ScheduleDay day;
  final int monthIndex;
  final _EventKind kind;
  const _UpcomingEvent({
    required this.member,
    required this.day,
    required this.monthIndex,
    required this.kind,
  });
}

class _Upcoming30Section extends StatelessWidget {
  final List<_UpcomingEvent> items;
  final Family family;
  const _Upcoming30Section({required this.items, required this.family});

  @override
  Widget build(BuildContext context) {
    final months = monthsFor(family.calendar);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.cake_outlined, color: AppColors.gold, size: 20),
            const SizedBox(width: 8),
            Text('Upcoming Birthdays & Thithi (Next 30 Days)',
                style: t.titleMedium),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'No family birthdays or Thithi falling in the next 30 days.',
                style: t.bodyMedium!.copyWith(color: AppColors.muted),
              ),
            ),
          )
        else
          ...items.map((u) {
            final dt = DateTime.tryParse(u.day.date);
            final dateLabel =
                dt != null ? DateFormat('EEE, d MMM').format(dt) : u.day.date;
            final iconEmoji = switch (u.kind) {
              _EventKind.star => '🪔',
              _EventKind.dob => '🎂',
              _EventKind.thithi => '🕉️',
            };
            final badge = u.day.offsetDays == 0
                ? 'TODAY $iconEmoji'
                : u.day.offsetDays == 1
                    ? 'TOMORROW $iconEmoji'
                    : 'In ${u.day.offsetDays} days $iconEmoji';
            final sub = switch (u.kind) {
              _EventKind.star =>
                'Star Birthday · ${nakshatraLabel(u.day.nakshatra)} · ${months[u.monthIndex]}',
              _EventKind.dob => 'English Birthday · $dateLabel',
              _EventKind.thithi =>
                'Thithi · ${tithiLabel(u.day.tithi)} · ${months[u.monthIndex]}',
            };
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                onTap: u.kind == _EventKind.thithi
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => WishBoardScreen(
                                family: family, preselected: u.member),
                          ),
                        ),
                leading: CircleAvatar(
                  backgroundColor: u.day.offsetDays == 0
                      ? AppColors.saffron
                      : AppColors.gold.withValues(alpha: 0.2),
                  child: Text(
                    u.member.name.isNotEmpty ? u.member.name[0] : '?',
                    style: TextStyle(
                      color:
                          u.day.offsetDays == 0 ? Colors.black : AppColors.gold,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(u.member.name,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(sub),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: u.day.offsetDays <= 1
                            ? AppColors.saffron
                            : AppColors.saffron.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: u.day.offsetDays <= 1
                              ? Colors.black
                              : AppColors.saffron,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(dateLabel,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _TodayCard extends StatelessWidget {
  final ScheduleDay today;
  final Family family;
  final String? gotram;
  final VoidCallback onOpen45DayCalendar;
  const _TodayCard({
    required this.today,
    required this.family,
    required this.onOpen45DayCalendar,
    this.gotram,
  });

  void _showSankalpamSheet(
      BuildContext context, DailyPanchangDetails details) {
    final city = family.location?['name'] as String?;
    final script = details.sankalpamScript(gotram: gotram, city: city);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.92,
        builder: (_, ctrl) => ListView(
          controller: ctrl,
          padding: const EdgeInsets.all(20),
          children: [
            Row(children: [
              const Icon(Icons.auto_awesome, color: AppColors.gold),
              const SizedBox(width: 8),
              Text('Daily Sankalpam & Timings',
                  style: Theme.of(context).textTheme.titleLarge),
            ]),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Daily Timings',
                        style: TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _timingRow('Rahu Kalam', details.rahuKalam),
                    _timingRow('Yamagandam', details.yamagandam),
                    _timingRow('Gulika Kalam', details.gulikaKalam),
                    _timingRow(
                        'Sunrise / Sunset', '${details.sunrise} / ${details.sunset}'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Panchang Variables',
                        style: TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    _timingRow('Samvatsara', details.samvatsara),
                    _timingRow('Ayana / Ritu', '${details.ayana} · ${details.ritu}'),
                    _timingRow('Masa / Paksha', '${details.masa} · ${details.paksha}'),
                    _timingRow('Tithi / Vara', '${details.tithi} · ${details.vara}'),
                    _timingRow('Nakshatra', details.nakshatra),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Sankalpam Script',
                            style: TextStyle(
                                color: AppColors.gold,
                                fontWeight: FontWeight.bold)),
                        TextButton.icon(
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('Copy'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: script));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Sankalpam copied!')),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(script, style: const TextStyle(height: 1.5)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _timingRow(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            Flexible(
              child: Text(v,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final months = monthsFor(family.calendar);
    final mIdx = family.calendar == CalendarSystem.amantaLunar
        ? today.amantaMonth
        : today.tamilMonth;
    final loc = family.location;
    final details = computeDailyDetails(
      today,
      calendar: family.calendar,
      lat: (loc?['lat'] as num?)?.toDouble() ?? 13.0827,
      lon: (loc?['lon'] as num?)?.toDouble() ?? 80.2707,
      tzHours: (loc?['tz'] as num?)?.toDouble() ?? 5.5,
    );
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.sacredGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: AppColors.saffron.withValues(alpha: 0.35),
              blurRadius: 30,
              offset: const Offset(0, 12)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text("TODAY'S NAKSHATRA",
                style: t.labelMedium!
                    .copyWith(color: Colors.white70, letterSpacing: 2)),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.black26,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              icon: const Icon(Icons.calendar_month, size: 16),
              label: const Text('Next 45 Days', style: TextStyle(fontSize: 12)),
              onPressed: onOpen45DayCalendar,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(nakshatraLabel(today.nakshatra),
            style: t.headlineSmall!
                .copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          '${months[mIdx]} · ${tithiLabel(today.tithi)}',
          style: t.bodySmall!.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 2),
        Text(
          '${today.date} · ${family.location?['name'] ?? 'Tamil Nadu'}',
          style: t.bodySmall!.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _pill('Rahu: ${details.rahuKalam}'),
            _pill('Yama: ${details.yamagandam}'),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white38),
              backgroundColor: Colors.black12,
            ),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Daily Sankalpam & Timings'),
            onPressed: () => _showSankalpamSheet(context, details),
          ),
        ),
      ]),
    );
  }

  Widget _pill(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label,
            style: const TextStyle(fontSize: 11.5, color: Colors.white)),
      );
}

class _MemberTile extends StatelessWidget {
  final Member member;
  final Family family;
  final bool isBirthday;
  final bool isMe;
  const _MemberTile({
    required this.member,
    required this.family,
    required this.isBirthday,
    this.isMe = false,
  });

  @override
  Widget build(BuildContext context) {
    final months = monthsFor(family.calendar);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBg(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: isBirthday
                ? AppColors.gold
                : AppColors.gold.withValues(alpha: 0.12),
            width: isBirthday ? 2 : 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: AppColors.saffron.withValues(alpha: 0.2),
          child: Text(member.name.isNotEmpty ? member.name[0] : '?',
              style: const TextStyle(color: AppColors.saffron)),
        ),
        title: Row(children: [
          Flexible(
            child: Text(member.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (isMe) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.saffron.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('You',
                  style: TextStyle(
                      fontSize: 10,
                      color: AppColors.saffron,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        ]),
        subtitle: Text(
          member.isDeceased
              ? [
                  '🙏 In Loving Memory',
                  if (member.thithi != null) tithiLabel(member.thithi!),
                  if ((member.thithiMonth ?? member.hinduMonth) != null)
                    months[(member.thithiMonth ?? member.hinduMonth)!],
                  if (member.relation.isNotEmpty) member.relation,
                ].join(' · ')
              : [
                  nakshatraLabel(member.janmaNakshatra),
                  member.hinduMonth != null
                      ? months[member.hinduMonth!]
                      : 'Set birth month',
                  if (member.relation.isNotEmpty) member.relation,
                ].join(' · '),
        ),
        trailing: isBirthday
            ? TextButton.icon(
                icon: const Text('🪔', style: TextStyle(fontSize: 20)),
                label: const Text('Wish'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => WishBoardScreen(
                          family: family, preselected: member)),
                ),
              )
            : Icon(
                member.inputMode == InputMode.auto
                    ? Icons.auto_awesome
                    : Icons.edit_note,
                color: AppColors.muted),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  AddMemberScreen(family: family, existing: member)),
        ),
      ),
    );
  }
}
