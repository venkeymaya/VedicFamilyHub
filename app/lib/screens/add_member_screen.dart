import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/vedic_data.dart';
import '../models/member.dart';
import '../services/repo.dart';
import '../widgets/city_picker.dart';

class AddMemberScreen extends StatefulWidget {
  final Family family;
  final Member? existing;
  const AddMemberScreen({super.key, required this.family, this.existing});

  @override
  State<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends State<AddMemberScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _name = TextEditingController();
  final _relation = TextEditingController();
  final _gotram = TextEditingController();

  // Manual
  int? _month;
  int? _star;

  // Auto
  DateTime? _date;
  TimeOfDay? _time;
  PlaceResult? _place;
  NakshatraResult? _resolved;

  // Tree links
  String? _parentId;
  String? _spouseId;
  String? _siblingId;
  List<Member> _others = [];
  List<({String familyName, Member member})> _otherFamMembers = [];

  // Deceased (Thithi only)
  bool _isDeceased = false;
  int? _thithiMonth;
  int _paksha = 0; // 0 = Shukla (Valarpirai), 1 = Krishna (Theipirai)
  int _tithiPos = 0; // 0..14

  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _parentId = e?.parentId;
    _spouseId = e?.spouseId;
    _siblingId = e?.siblingId;
    if (e != null && (e.isDeceased || e.thithi != null)) {
      _isDeceased = true;
      _thithiMonth = e.thithiMonth ?? e.hinduMonth;
      if (e.thithi != null) {
        _paksha = e.thithi! >= 15 ? 1 : 0;
        _tithiPos = e.thithi! % 15;
      }
    }
    context.read<Repo>().members(widget.family.id).first.then((list) {
      if (!mounted) return;
      setState(() => _others =
          list.where((m) => m.id != widget.existing?.id).toList());
    });
    if (e == null) {
      context.read<Repo>().otherFamilyMembers(widget.family.id).then((list) {
        if (!mounted) return;
        setState(() => _otherFamMembers = list);
      });
    }
    _tabs = TabController(
        length: 2, vsync: this, initialIndex: e?.inputMode == InputMode.auto ? 1 : 0);
    if (e != null) {
      _name.text = e.name;
      _relation.text = e.relation;
      _gotram.text = e.gotram ?? '';
      _month = e.hinduMonth;
      _star = e.janmaNakshatra;
      if (e.dob != null) {
        _date = e.dob;
        _time = TimeOfDay.fromDateTime(e.dob!);
      }
      if (e.birthPlace != null) {
        final b = e.birthPlace!;
        _place = PlaceResult(b.name, b.lat, b.lon, b.tzOffsetHours);
        _resolved = NakshatraResult(e.janmaNakshatra, e.pada, e.rashi);
      }
    }
  }

  DateTime? get _dob => _date == null || _time == null
      ? null
      : DateTime(_date!.year, _date!.month, _date!.day, _time!.hour, _time!.minute);

  Future<void> _calculate() async {
    setState(() => _busy = true);
    try {
      final r = await context.read<Repo>().resolveNakshatra(_dob!, _place!);
      setState(() {
        _resolved = r;
        _month = widget.family.calendar == CalendarSystem.amantaLunar
            ? r.amantaMonth
            : r.tamilMonth;
      });
    } catch (e) {
      _snack('Could not calculate Nakshatra: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _pickFromOtherFamily() async {
    final chosen = await showModalBottomSheet<Member>(
      context: context,
      backgroundColor: AppColors.cardBg(context),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text('Copy from another family',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            for (final item in _otherFamMembers)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.saffron.withValues(alpha: 0.2),
                  child: Text(
                    item.member.name.isNotEmpty ? item.member.name[0] : '?',
                    style: const TextStyle(color: AppColors.saffron),
                  ),
                ),
                title: Text(item.member.name),
                subtitle: Text(item.familyName),
                onTap: () => Navigator.pop(ctx, item.member),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await context.read<Repo>().copyMemberToFamily(widget.family.id, chosen);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _snack('Could not copy: $e');
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return _snack('Please enter a name');
    final auto = !_isDeceased && _tabs.index == 1;
    if (_isDeceased) {
      if (_thithiMonth == null) return _snack('Please choose the Thithi month');
    } else {
      if (!auto && _star == null) return _snack('Please choose a Nakshatra');
      if (auto && _resolved == null) {
        return _snack('Please calculate the Nakshatra first');
      }
      if (_month == null) return _snack('Please choose a birth month');
    }

    final m = Member(
      id: widget.existing?.id ?? '',
      name: _name.text.trim(),
      relation: _relation.text.trim(),
      gotram: _gotram.text.trim().isEmpty ? null : _gotram.text.trim(),
      parentId: _parentId,
      spouseId: _spouseId,
      siblingId: _siblingId,
      inputMode: auto ? InputMode.auto : InputMode.manual,
      hinduMonth: _isDeceased ? null : _month,
      janmaNakshatra: _isDeceased ? (_star ?? 0) : (auto ? _resolved!.nakshatra : _star!),
      pada: _isDeceased ? null : (auto ? _resolved!.pada : null),
      rashi: _isDeceased ? null : (auto ? _resolved!.rashi : null),
      dob: _isDeceased ? null : (auto ? _dob : _date),
      birthPlace: (!_isDeceased && auto)
          ? BirthPlace(_place!.name, _place!.lat, _place!.lon, _place!.tzOffsetHours)
          : null,
      linkedUid: widget.existing?.linkedUid,
      createdBy: widget.existing?.createdBy,
      isDeceased: _isDeceased,
      thithi: _isDeceased ? (_paksha * 15 + _tithiPos) : null,
      thithiMonth: _isDeceased ? _thithiMonth : null,
    );
    setState(() => _busy = true);
    try {
      await context.read<Repo>().saveMember(widget.family.id, m);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _snack('Save failed: $e');
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final months = monthsFor(widget.family.calendar);
    final uid = context.read<Repo>().uid;
    final e = widget.existing;
    final canEdit = e == null ||
        uid == widget.family.ownerUid ||
        e.createdBy == uid ||
        e.linkedUid == uid;
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null
            ? 'Add member'
            : (canEdit ? 'Edit member' : 'Member details')),
        actions: [
          if (e == null && _otherFamMembers.isNotEmpty)
            IconButton(
              tooltip: 'Copy from another family',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: _busy ? null : _pickFromOtherFamily,
            ),
          if (e != null && canEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await context
                    .read<Repo>()
                    .deleteMember(widget.family.id, widget.existing!.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
        bottom: _isDeceased
            ? null
            : TabBar(
                controller: _tabs,
                indicatorColor: AppColors.saffron,
                labelColor: AppColors.saffron,
                tabs: const [
                  Tab(icon: Icon(Icons.edit_note), text: 'I know the star'),
                  Tab(icon: Icon(Icons.auto_awesome), text: 'Calculate from birth'),
                ],
              ),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(children: [
            TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: TextField(
                      controller: _relation,
                      decoration: const InputDecoration(
                          labelText: 'Relation (e.g. Mother)'))),
              const SizedBox(width: 10),
              Expanded(
                  child: TextField(
                      controller: _gotram,
                      decoration:
                          const InputDecoration(labelText: 'Gotram (optional)'))),
            ]),
            if (_others.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _others.any((m) => m.id == _parentId)
                        ? _parentId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Child of (tree)'),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('— none —')),
                      for (final m in _others)
                        DropdownMenuItem<String?>(
                            value: m.id,
                            child: Text(m.name, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _parentId = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String?>(
                    initialValue: _others.any((m) => m.id == _spouseId)
                        ? _spouseId
                        : null,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Spouse of (tree)'),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('— none —')),
                      for (final m in _others)
                        DropdownMenuItem<String?>(
                            value: m.id,
                            child: Text(m.name, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _spouseId = v),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _others.any((m) => m.id == _siblingId)
                    ? _siblingId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Sibling of (Brother / Sister)'),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('— none —')),
                  for (final m in _others)
                    DropdownMenuItem<String?>(
                        value: m.id,
                        child: Text(m.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _siblingId = v),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('In Loving Memory (Deceased)',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text(
                'Track Thithi only (no birthday alerts)',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              value: _isDeceased,
              onChanged: (v) => setState(() => _isDeceased = v),
            ),
          ]),
        ),
        Expanded(
          child: _isDeceased
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [_thithiCard(months)],
                )
              : TabBarView(controller: _tabs, children: [
            // ---------- Manual ----------
            ListView(padding: const EdgeInsets.all(16), children: [
              DropdownButtonFormField<int>(
                initialValue: _month,
                decoration: InputDecoration(
                    labelText:
                        'Birth month (${widget.family.calendar == CalendarSystem.tamilSolar ? 'Tamil' : 'Lunar'})'),
                items: [
                  for (var i = 0; i < 12; i++)
                    DropdownMenuItem(value: i, child: Text(months[i])),
                ],
                onChanged: (v) => setState(() => _month = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _star,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Nakshatra'),
                items: [
                  for (var i = 0; i < 27; i++)
                    DropdownMenuItem(value: i, child: Text(nakshatraLabel(i))),
                ],
                onChanged: (v) => setState(() => _star = v),
              ),
              const SizedBox(height: 12),
              const Text(
                'Birthdays are celebrated once a year when both the birth month and Nakshatra match (e.g. Karthigai · Poorattathi).',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                icon: const Icon(Icons.cake_outlined),
                label: Text(_date == null
                    ? 'English Date of Birth (optional, for DOB alert)'
                    : 'DOB: ${DateFormat('d MMM yyyy').format(_date!)}'),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: DateTime.now(),
                    initialDate: _date ?? DateTime(1990),
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
            ]),
            // ---------- Automatic ----------
            ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today),
                    label: Text(_date == null
                        ? 'Date of birth'
                        : DateFormat('d MMM yyyy').format(_date!)),
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                        initialDate: _date ?? DateTime(1990),
                      );
                      if (d != null) setState(() { _date = d; _resolved = null; });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.schedule),
                    label: Text(_time == null ? 'Exact time' : _time!.format(context)),
                    onPressed: () async {
                      final t = await showTimePicker(
                          context: context,
                          initialTime: _time ?? const TimeOfDay(hour: 6, minute: 0));
                      if (t != null) setState(() { _time = t; _resolved = null; });
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              CityPicker(
                label: 'Birth city',
                initial: _place,
                onSelected: (p) => setState(() { _place = p; _resolved = null; }),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: _busy
                    ? const SizedBox(
                        width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome),
                label: const Text('Calculate Janma Nakshatra'),
                onPressed: _busy || _dob == null || _place == null ? null : _calculate,
              ),
              if (_resolved != null) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Janma Nakshatra',
                              style: TextStyle(color: AppColors.muted)),
                          Text(nakshatraLabel(_resolved!.nakshatra),
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.gold)),
                          if (_resolved!.pada != null)
                            Text('Pada ${_resolved!.pada}'
                                '${_resolved!.rashi != null ? ' · Rashi: ${_resolved!.rashi}' : ''}'),
                        ]),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  key: ValueKey('auto_month_$_month'),
                  initialValue: _month,
                  decoration: InputDecoration(
                      labelText:
                          'Birth month (${widget.family.calendar == CalendarSystem.tamilSolar ? 'Tamil' : 'Lunar'})'),
                  items: [
                    for (var i = 0; i < 12; i++)
                      DropdownMenuItem(value: i, child: Text(months[i])),
                  ],
                  onChanged: (v) => setState(() => _month = v),
                ),
              ],
            ]),
          ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: canEdit
                ? SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                        onPressed: _busy ? null : _save,
                        child: const Text('Save')),
                  )
                : Text(
                    'Only the family admin or the person who added this member can edit or delete it.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: AppColors.mutedText(context), fontSize: 13),
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _thithiCard(List<String> months) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Thithi Details (Annual Remembrance)',
                style: TextStyle(
                    fontWeight: FontWeight.w600, color: AppColors.gold)),
            const SizedBox(height: 4),
            const Text(
              'Alerts fire for the family on this Month + Paksha + Tithi.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _thithiMonth,
              decoration: InputDecoration(
                  labelText:
                      'Thithi month (${widget.family.calendar == CalendarSystem.tamilSolar ? 'Tamil' : 'Lunar'})'),
              items: [
                for (var i = 0; i < 12; i++)
                  DropdownMenuItem(value: i, child: Text(months[i])),
              ],
              onChanged: (v) => setState(() => _thithiMonth = v),
            ),
            const SizedBox(height: 10),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                    value: 0, label: Text('Shukla (Valarpirai)')),
                ButtonSegment(
                    value: 1, label: Text('Krishna (Theipirai)')),
              ],
              selected: {_paksha},
              onSelectionChanged: (s) => setState(() => _paksha = s.first),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _tithiPos,
              decoration: const InputDecoration(labelText: 'Tithi'),
              items: [
                for (var i = 0; i < 14; i++)
                  DropdownMenuItem(value: i, child: Text(tithiNames[i])),
                DropdownMenuItem(
                    value: 14,
                    child: Text(_paksha == 0 ? 'Pournami' : 'Amavasai')),
              ],
              onChanged: (v) => setState(() => _tithiPos = v ?? 0),
            ),
          ],
        ),
      ),
    );
  }
}
