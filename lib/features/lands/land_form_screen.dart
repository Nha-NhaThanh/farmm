import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Create (land == null) or edit (land != null). Pops `true` when saved.
class LandFormScreen extends StatefulWidget {
  final Land? land;
  const LandFormScreen({super.key, this.land});

  @override
  State<LandFormScreen> createState() => _LandFormScreenState();
}

class _LandFormScreenState extends State<LandFormScreen> {
  static const _units = ['ha', 'm2', 'acre'];
  static const _statuses = ['active', 'fallow', 'archived'];

  final _formKey = GlobalKey<FormState>();
  final _repo = LandRepository();

  late final _name = TextEditingController(text: widget.land?.name);
  late final _crop = TextEditingController(text: widget.land?.cropType);
  late final _area = TextEditingController(
      text: widget.land?.area == null ? '' : widget.land!.area.toString());
  late final _soil = TextEditingController(text: widget.land?.soilType);
  late final _location = TextEditingController(text: widget.land?.locationNote);
  late final _notes = TextEditingController(text: widget.land?.notes);
  late String _unit = widget.land?.areaUnit ?? 'ha';
  late String _status = widget.land?.status ?? 'active';

  bool _saving = false;
  Map<String, String> _serverErrors = {};

  bool get _isEdit => widget.land != null;

  @override
  void dispose() {
    for (final c in [_name, _crop, _area, _soil, _location, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }


  Future<void> _save() async {
    if (_saving) return;

    setState(() => _serverErrors = {});

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final areaText = _area.text.trim();
    final areaValue = double.tryParse(areaText);

    if (areaValue == null || areaValue < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid area'),
        ),
      );
      return;
    }

    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'crop_type': _text(_crop),
      'area': areaValue,
      'area_unit': _unit,
      'soil_type': _text(_soil),
      'location_note': _text(_location),
      'status': _status,
      'notes': _text(_notes),
    };

    setState(() => _saving = true);

    try {
      if (_isEdit) {
        await _repo.update(widget.land!.id, body);
      } else {
        await _repo.create(body);
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;

      setState(() {
        _serverErrors = e.fieldErrors;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e, st) {
      debugPrint('Save land failed: $e\n$st');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save land: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit land' : 'New land')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Plot name *'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Please enter a name';
                return _serverErrors['name'];
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _crop,
              decoration: const InputDecoration(labelText: 'Crop type'),
            ),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _area,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Area'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Please enter area';
                    }

                    final n = double.tryParse(v.trim());

                    if (n == null || n < 0) {
                      return 'Enter a valid number';
                    }

                    return _serverErrors['area'];
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _unit,
                  decoration: const InputDecoration(labelText: 'Unit'),
                  items: _units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                  onChanged: (v) => setState(() => _unit = v!),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _soil,
              decoration: const InputDecoration(labelText: 'Soil type'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _location,
              decoration: const InputDecoration(labelText: 'Location / address note'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: _statuses.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
              onChanged: (v) => setState(() => _status = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
