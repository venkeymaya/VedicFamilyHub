import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';

class SlokaVerse {
  final String ta;
  final String sa;
  const SlokaVerse({required this.ta, required this.sa});

  factory SlokaVerse.fromJson(Map<String, dynamic> j) => SlokaVerse(
        ta: j['ta'] as String? ?? '',
        sa: j['sa'] as String? ?? '',
      );
}

class SlokaEntry {
  final String id;
  final String title;
  final String subtitle;
  final String deity;
  final List<SlokaVerse> verses;

  const SlokaEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.deity,
    required this.verses,
  });

  factory SlokaEntry.fromJson(Map<String, dynamic> j) => SlokaEntry(
        id: j['id'] as String? ?? '',
        title: j['title'] as String? ?? '',
        subtitle: j['subtitle'] as String? ?? '',
        deity: j['deity'] as String? ?? '',
        verses: (j['verses'] as List<dynamic>? ?? [])
            .map((e) => SlokaVerse.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

Future<List<SlokaEntry>>? _cachedLibrary;
Future<List<SlokaEntry>> loadSlokaLibrary() => _cachedLibrary ??= (() async {
      final raw = await rootBundle.loadString('assets/slokas/slokas.json');
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SlokaEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    })();

enum SlokaScript { tamil, sanskrit }

enum ReaderPaper {
  sacredDark('Sacred Dark', AppColors.bg, AppColors.surface, AppColors.text),
  parchment(
      'Warm Paper', Color(0xFFFAF3E0), Color(0xFFF3E7CB), Color(0xFF2C1B10)),
  highContrast('High Contrast', Colors.white, Color(0xFFF4F4F4), Colors.black),
  temple('Temple Saffron', Color(0xFF1F1209), Color(0xFF2E1B0E),
      Color(0xFFFFD89B));

  final String label;
  final Color bg, card, ink;
  const ReaderPaper(this.label, this.bg, this.card, this.ink);
}

class SlokasListScreen extends StatefulWidget {
  const SlokasListScreen({super.key});

  @override
  State<SlokasListScreen> createState() => _SlokasListScreenState();
}

class _SlokasListScreenState extends State<SlokasListScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedDeity = 'All';

  static const _deityOrder = [
    'Ganesha',
    'Murugan',
    'Shiva',
    'Vishnu',
    'Krishna',
    'Devi',
    'Lakshmi',
    'Saraswati',
  ];

  static const _deityAliases = <String, List<String>>{
    'Ganesha': ['ganapathi', 'ganapati', 'vinayagar', 'vinayaka', 'pillaiyar'],
    'Murugan': ['skanda', 'subramanya', 'karthikeya', 'shanmuga', 'kanda', 'sashti', 'shashti'],
    'Shiva': ['siva', 'nataraja', 'rudra', 'thiruvasagam', 'sivapuranam'],
    'Vishnu': ['narayana', 'perumal', 'venkateswara', 'hari', 'sahasranamam'],
    'Krishna': ['kannan', 'govinda', 'gopala', 'vallabhacharya', 'madhura'],
    'Devi': ['amman', 'durga', 'parvati', 'lalitha', 'lalita', 'abirami', 'abhirami', 'mahishasura', 'marthini', 'mardini', 'chandika'],
    'Lakshmi': ['mahalakshmi', 'kanakadara', 'kanakadhara', 'ashtothram', 'ashtottaram', '108'],
    'Saraswati': ['saraswathi', 'sarada', 'ashtothram', 'ashtottaram', '108'],
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Normalizes English transliteration differences (e.g. dh->d, th->t, bh->b,
  /// sh->s, ee->i, oo->u) so users can search freely in English.
  static String _norm(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\u0B80-\u0BFF\u0900-\u097F]+'), ' ')
        .replaceAll('dh', 'd')
        .replaceAll('th', 't')
        .replaceAll('bh', 'b')
        .replaceAll('ph', 'p')
        .replaceAll('kh', 'k')
        .replaceAll('gh', 'g')
        .replaceAll('sh', 's')
        .replaceAll('ee', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('aa', 'a')
        .trim();
  }

  bool _matches(SlokaEntry s, String rawQuery) {
    if (_selectedDeity != 'All' && s.deity != _selectedDeity) return false;
    final q = rawQuery.trim();
    if (q.isEmpty) return true;

    final qLower = q.toLowerCase();
    final qNorm = _norm(q);
    final aliases = (_deityAliases[s.deity] ?? const []).join(' ');
    final searchable = '${s.title} ${s.deity} ${s.subtitle} ${s.id} $aliases';

    if (searchable.toLowerCase().contains(qLower)) return true;
    if (qNorm.isNotEmpty && _norm(searchable).contains(qNorm)) return true;

    // Also allow searching inside Tamil or Sanskrit verse text.
    return s.verses.any(
      (v) => v.ta.toLowerCase().contains(qLower) || v.sa.toLowerCase().contains(qLower),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daily Slokas & Stotrams')),
      body: FutureBuilder<List<SlokaEntry>>(
        future: loadSlokaLibrary(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load slokas: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final library = snap.data!;
          final deities = <String>{
            for (final d in _deityOrder)
              if (library.any((s) => s.deity == d)) d,
            for (final s in library) s.deity,
          }.toList();

          final filtered = library.where((s) => _matches(s, _query)).toList();

          // Group filtered slokas by deity preserving _deityOrder.
          final grouped = <String, List<SlokaEntry>>{};
          for (final d in deities) {
            final items = filtered.where((s) => s.deity == d).toList();
            if (items.isNotEmpty) grouped[d] = items;
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search sloka or God (e.g. Lakshmi, Abirami, Ganesha)…',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('All (${library.length})'),
                        selected: _selectedDeity == 'All',
                        selectedColor: AppColors.saffron.withValues(alpha: 0.25),
                        onSelected: (_) => setState(() => _selectedDeity = 'All'),
                      ),
                    ),
                    for (final d in deities)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(d),
                          selected: _selectedDeity == d,
                          selectedColor: AppColors.saffron.withValues(alpha: 0.25),
                          onSelected: (_) => setState(() =>
                              _selectedDeity = _selectedDeity == d ? 'All' : d),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: grouped.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'No slokas matched "$_query".\nTry searching by deity (e.g. Devi, Lakshmi, Vishnu) or sloka name.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.mutedText(context)),
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          for (final entry in grouped.entries) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                              child: Row(
                                children: [
                                  Text(
                                    entry.key.toUpperCase(),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: AppColors.gold,
                                          letterSpacing: 1.1,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '(${entry.value.length})',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: AppColors.mutedText(context),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            for (final s in entry.value)
                              Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  leading: CircleAvatar(
                                    backgroundColor:
                                        AppColors.saffron.withValues(alpha: 0.2),
                                    child: const Text('ॐ',
                                        style: TextStyle(
                                            color: AppColors.saffron,
                                            fontSize: 20)),
                                  ),
                                  title: Text(s.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600)),
                                  subtitle: Text(s.subtitle),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) =>
                                            SlokaReaderScreen(sloka: s)),
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SlokaReaderScreen extends StatefulWidget {
  final SlokaEntry sloka;
  const SlokaReaderScreen({super.key, required this.sloka});

  @override
  State<SlokaReaderScreen> createState() => _SlokaReaderScreenState();
}

class _SlokaReaderScreenState extends State<SlokaReaderScreen> {
  SlokaScript _script = SlokaScript.tamil;
  double _fontSize = 19;
  ReaderPaper _paper = ReaderPaper.sacredDark;

  @override
  Widget build(BuildContext context) {
    final isTamil = _script == SlokaScript.tamil;
    final verseStyle = (isTamil
            ? GoogleFonts.notoSansTamil(fontSize: _fontSize, height: 1.75)
            : GoogleFonts.notoSansDevanagari(fontSize: _fontSize, height: 1.75))
        .copyWith(color: _paper.ink);

    return Scaffold(
      backgroundColor: _paper.bg,
      appBar: AppBar(
        foregroundColor: _paper.ink,
        title: Text(widget.sloka.title,
            style: TextStyle(color: _paper.ink, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Font size & color',
            icon: const Icon(Icons.text_fields),
            onPressed: _showDisplaySheet,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: SegmentedButton<SlokaScript>(
              segments: const [
                ButtonSegment(
                    value: SlokaScript.tamil, label: Text('தமிழ் (Tamil)')),
                ButtonSegment(
                    value: SlokaScript.sanskrit,
                    label: Text('संस्कृतम् (Sanskrit)')),
              ],
              selected: {_script},
              onSelectionChanged: (s) => setState(() => _script = s.first),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              itemCount: widget.sloka.verses.length,
              itemBuilder: (_, i) {
                final v = widget.sloka.verses[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _paper.card,
                    borderRadius: BorderRadius.circular(18),
                    border:
                        Border.all(color: AppColors.gold.withValues(alpha: 0.2)),
                  ),
                  child: SelectableText(isTamil ? v.ta : v.sa, style: verseStyle),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showDisplaySheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reading Settings',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Font Size',
                        style: TextStyle(color: AppColors.muted)),
                    Text('${_fontSize.round()} pt',
                        style: const TextStyle(
                            color: AppColors.gold,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
                Slider(
                  min: 14,
                  max: 30,
                  divisions: 16,
                  value: _fontSize,
                  activeColor: AppColors.saffron,
                  onChanged: (v) {
                    setState(() => _fontSize = v);
                    setSheet(() {});
                  },
                ),
                const SizedBox(height: 12),
                const Text('Reading Color',
                    style: TextStyle(color: AppColors.muted)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in ReaderPaper.values)
                      ChoiceChip(
                        avatar: CircleAvatar(
                          backgroundColor: p.bg,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: p.ink, width: 1.5),
                            ),
                          ),
                        ),
                        label: Text(p.label),
                        selected: _paper == p,
                        selectedColor: AppColors.saffron.withValues(alpha: 0.3),
                        onSelected: (_) {
                          setState(() => _paper = p);
                          setSheet(() {});
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
