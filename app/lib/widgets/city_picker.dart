import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/repo.dart';

/// Debounced city search backed by the `searchPlaces` Cloud Function
/// (Google Places + Time Zone API, key kept server-side).
class CityPicker extends StatefulWidget {
  final String label;
  final PlaceResult? initial;
  final ValueChanged<PlaceResult> onSelected;
  const CityPicker(
      {super.key, required this.label, required this.onSelected, this.initial});

  @override
  State<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<CityPicker> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<PlaceResult> _results = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ctrl.text = widget.initial?.name ?? '';
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    if (q.trim().length < 3) return setState(() => _results = []);
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      setState(() => _loading = true);
      try {
        final r = await context.read<Repo>().searchPlaces(q.trim());
        if (mounted) setState(() => _results = r);
      } catch (_) {
        if (mounted) setState(() => _results = []);
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      TextField(
        controller: _ctrl,
        onChanged: _onChanged,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.location_on_outlined),
          suffixIcon: _loading
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)))
              : null,
        ),
      ),
      ..._results.map((p) => ListTile(
            dense: true,
            leading: const Icon(Icons.place, size: 18),
            title: Text(p.name),
            subtitle: Text(
                '${p.lat.toStringAsFixed(3)}, ${p.lon.toStringAsFixed(3)} · UTC${p.tzOffsetHours >= 0 ? '+' : ''}${p.tzOffsetHours}'),
            onTap: () {
              _ctrl.text = p.name;
              setState(() => _results = []);
              FocusScope.of(context).unfocus();
              widget.onSelected(p);
            },
          )),
    ]);
  }
}
