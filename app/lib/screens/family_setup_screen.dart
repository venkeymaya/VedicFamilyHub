import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/vedic_data.dart';
import '../services/repo.dart';
import '../widgets/city_picker.dart';
import 'how_to_use_screen.dart';

class FamilySetupScreen extends StatefulWidget {
  final bool popOnComplete;
  const FamilySetupScreen({super.key, this.popOnComplete = false});
  @override
  State<FamilySetupScreen> createState() => _FamilySetupScreenState();
}

class _FamilySetupScreenState extends State<FamilySetupScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  late PlaceResult _home = PlaceResult(
    tamilNaduCities.first.name,
    tamilNaduCities.first.lat,
    tamilNaduCities.first.lon,
    tamilNaduCities.first.tz,
  );
  bool _busy = false;

  Future<void> _run(Future<String> Function() f) async {
    setState(() => _busy = true);
    try {
      final id = await f();
      if (mounted && widget.popOnComplete) {
        Navigator.pop(context, id);
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        final msg = e.code == 'not-found'
            ? 'No family found with that 6-digit code. Please check and try again.'
            : (e.message ?? 'Could not complete request.');
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Something went wrong. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repo>();
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up a family'),
        actions: [
          IconButton(
            tooltip: 'Switch Light / Dark theme',
            icon: Icon(AppColors.isDark(context)
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined),
            onPressed: () => context.read<ThemeController>().toggle(),
          ),
          IconButton(
            tooltip: 'How to use',
            icon: const Icon(Icons.help_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HowToUseScreen()),
            ),
          ),
          if (!widget.popOnComplete)
            IconButton(
              tooltip: 'Sign out / Switch account',
              icon: const Icon(Icons.logout),
              onPressed: () => FirebaseAuth.instance.signOut(),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Create a new family', style: t.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Your home city sets local sunrise for the 45-day Nakshatra calendar.',
          style: t.bodyMedium!.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _name,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Family name (e.g. Iyer Family / Amma Side)',
          ),
        ),
        const SizedBox(height: 14),
        Text('Quick select (Tamil Nadu)',
            style: t.labelMedium!.copyWith(color: AppColors.muted)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final c in tamilNaduCities)
              ChoiceChip(
                label: Text(c.name.split(',').first),
                selected: _home.name == c.name,
                selectedColor: AppColors.saffron.withValues(alpha: 0.25),
                onSelected: (_) => setState(() => _home =
                    PlaceResult(c.name, c.lat, c.lon, c.tz)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        CityPicker(
          key: ValueKey(_home.name),
          label: 'Home city (or search another city)',
          initial: _home,
          onSelected: (p) => setState(() => _home = p),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy || _name.text.trim().isEmpty
              ? null
              : () => _run(() => repo.createFamily(_name.text.trim(), _home)),
          child: const Text('Create family'),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 28),
          child: Row(children: [
            Expanded(child: Divider()),
            Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text('OR')),
            Expanded(child: Divider()),
          ]),
        ),
        Text('Join an existing family', style: t.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Enter the 6-digit invite code shared by a family member.',
          style: t.bodyMedium!.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 12),
          decoration:
              const InputDecoration(counterText: '', hintText: '••••••'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy || _code.text.length != 6
              ? null
              : () => _run(() => repo.joinFamily(_code.text)),
          child: const Text('Join family'),
        ),
      ]),
    );
  }
}
