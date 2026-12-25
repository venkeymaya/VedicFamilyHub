import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/member.dart';
import '../services/repo.dart';

const _blessings = <String>[
  'Many happy returns on your Nakshatra birthday! May the stars bless you with health and joy. 🪔',
  'பிறந்தநாள் வாழ்த்துக்கள்! இறைவன் அருளால் நலமும் வளமும் பெருக! 🙏',
  'ஆயுஷ்மான் பவ! Wishing you a long, healthy and blessed life.',
  'Happy Janma Nakshatra! May Lord Ganesha remove all obstacles from your path.',
];

class WishBoardScreen extends StatefulWidget {
  final Family family;
  final Member? preselected;
  const WishBoardScreen({super.key, required this.family, this.preselected});

  @override
  State<WishBoardScreen> createState() => _WishBoardScreenState();
}

class _WishBoardScreenState extends State<WishBoardScreen> {
  final _text = TextEditingController();
  Member? _forMember;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _forMember = widget.preselected;
  }

  Future<void> _post() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await context
          .read<Repo>()
          .postWish(widget.family.id, text, forMember: _forMember);
      _text.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not post: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    final me = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.family.name} · Wish Board')),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<List<Wish>>(
            stream: repo.wishes(widget.family.id),
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(child: Text('Could not load wishes: ${snap.error}'));
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final wishes = snap.data!;
              if (wishes.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No wishes yet.\nBe the first to share a blessing with the family. 🙏',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: wishes.length,
                itemBuilder: (_, i) {
                  final w = wishes[i];
                  final mine = w.authorUid == me;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor:
                                  AppColors.saffron.withValues(alpha: 0.2),
                              child: Text(
                                w.authorName.isNotEmpty ? w.authorName[0] : '?',
                                style: const TextStyle(
                                    color: AppColors.saffron, fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                w.forMemberName != null
                                    ? '${w.authorName}  →  ${w.forMemberName}'
                                    : w.authorName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (mine)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () =>
                                    repo.deleteWish(widget.family.id, w.id),
                              ),
                          ]),
                          const SizedBox(height: 8),
                          Text(w.text, style: const TextStyle(height: 1.4)),
                          if (w.createdAt != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              DateFormat('d MMM, h:mm a').format(w.createdAt!),
                              style: const TextStyle(
                                  color: AppColors.muted, fontSize: 11),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        _Composer(
          family: widget.family,
          controller: _text,
          forMember: _forMember,
          busy: _busy,
          onForMember: (m) => setState(() => _forMember = m),
          onSend: _post,
        ),
      ]),
    );
  }
}

class _Composer extends StatelessWidget {
  final Family family;
  final TextEditingController controller;
  final Member? forMember;
  final bool busy;
  final ValueChanged<Member?> onForMember;
  final VoidCallback onSend;
  const _Composer({
    required this.family,
    required this.controller,
    required this.forMember,
    required this.busy,
    required this.onForMember,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    return Material(
      color: AppColors.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              12, 10, 12, MediaQuery.of(context).viewInsets.bottom > 0 ? 10 : 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final b in _blessings)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(
                          b.length > 28 ? '${b.substring(0, 28)}…' : b,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => controller.text = b,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<Member>>(
              stream: repo.members(family.id),
              builder: (_, ms) {
                final members = ms.data ?? [];
                return DropdownButtonFormField<String?>(
                  initialValue: forMember?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Wish for (optional)',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('Whole family')),
                    for (final m in members)
                      DropdownMenuItem<String?>(
                          value: m.id, child: Text(m.name)),
                  ],
                  onChanged: (id) => onForMember(
                      members.where((m) => m.id == id).firstOrNull),
                );
              },
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    hintText: 'Write a wish or blessing…',
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.saffron,
                    foregroundColor: Colors.black),
                onPressed: busy ? null : onSend,
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
