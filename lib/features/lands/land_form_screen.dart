import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Thêm (land == null) hoặc sửa (land != null) vườn. Trả về true khi đã lưu.
class LandFormScreen extends StatefulWidget {
  final Land? land;
  const LandFormScreen({super.key, this.land});

  @override
  State<LandFormScreen> createState() => _LandFormScreenState();
}

class _LandFormScreenState extends State<LandFormScreen> {
  static const _units = ['ha', 'm2', 'acre'];
  static const _statuses = {'active': 'Đang canh tác', 'fallow': 'Nghỉ đất', 'archived': 'Lưu trữ'};
  static const _categories = {'short_cycle': 'Cây ngắn ngày (rau màu...)', 'perennial_tree': 'Cây ăn trái lâu năm'};

  final _formKey = GlobalKey<FormState>();
  final _repo = LandRepository();

  late final _name = TextEditingController(text: widget.land?.name);
  late final _crop = TextEditingController(text: widget.land?.cropType);
  late final _area = TextEditingController(text: widget.land?.area == null ? '' : Format.qty(widget.land!.area!));
  late final _trees = TextEditingController(text: widget.land?.treeCount?.toString() ?? '');
  late final _soil = TextEditingController(text: widget.land?.soilType);
  late final _location = TextEditingController(text: widget.land?.locationNote);
  late final _notes = TextEditingController(text: widget.land?.notes);
  late String _unit = widget.land?.areaUnit ?? 'ha';
  late String _status = widget.land?.status ?? 'active';
  late String _category = widget.land?.cropCategory ?? 'short_cycle';

  bool _saving = false;
  Map<String, String> _serverErrors = {};

  bool get _isEdit => widget.land != null;

  @override
  void dispose() {
    for (final c in [_name, _crop, _area, _trees, _soil, _location, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) {
    final v = c.text.trim();
    return v.isEmpty ? null : v;
  }

  Future<void> _save() async {
    setState(() => _serverErrors = {});
    if (!_formKey.currentState!.validate()) return;

    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'crop_category': _category,
      'crop_type': _text(_crop),
      'area': Format.parse(_area.text),
      'area_unit': _unit,
      'tree_count': _category == 'perennial_tree' ? int.tryParse(_trees.text.trim()) : null,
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
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _serverErrors = e.fieldErrors);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e, st) {
      debugPrint('Lưu vườn thất bại: $e\n$st');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Sửa mảnh đất' : 'Thêm mảnh đất')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tên vườn *'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên vườn' : _serverErrors['name'],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Nhóm cây trồng'),
              items: _categories.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _crop, decoration: const InputDecoration(labelText: 'Loại cây trồng')),
            if (_category == 'perennial_tree') ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _trees,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Số lượng cây'),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return _serverErrors['tree_count'];
                  final n = int.tryParse(v.trim());
                  return (n == null || n < 0) ? 'Nhập số nguyên' : _serverErrors['tree_count'];
                },
              ),
            ],
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _area,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Diện tích'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return _serverErrors['area'];
                    final n = Format.parse(v);
                    return (n == null || n < 0) ? 'Nhập một số hợp lệ' : _serverErrors['area'];
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _unit,
                  decoration: const InputDecoration(labelText: 'Đơn vị'),
                  items: _units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
                  onChanged: (v) => setState(() => _unit = v!),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(controller: _soil, decoration: const InputDecoration(labelText: 'Loại đất')),
            const SizedBox(height: 12),
            TextFormField(controller: _location, decoration: const InputDecoration(labelText: 'Vị trí / địa chỉ')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Trạng thái'),
              items: _statuses.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setState(() => _status = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Ghi chú')),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}
