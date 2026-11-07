import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'crop_model.dart';
import 'crop_repository.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Thêm (land == null) hoặc sửa (land != null) vườn. Trả về true khi đã lưu.
/// Loại cây trồng được chọn từ danh sách theo nhóm cây; quản trị viên thêm loại mới trên trang quản trị.
class LandFormScreen extends StatefulWidget {
  final Land? land;
  const LandFormScreen({super.key, this.land});

  @override
  State<LandFormScreen> createState() => _LandFormScreenState();
}

class _LandFormScreenState extends State<LandFormScreen> {
  static const _units = ['ha', 'm2', 'acre'];
  static const _statuses = {'active': 'Đang canh tác', 'fallow': 'Nghỉ đất', 'archived': 'Lưu trữ'};

  final _formKey = GlobalKey<FormState>();
  final _repo = LandRepository();
  final _cropRepo = CropRepository();

  late final _name = TextEditingController(text: widget.land?.name);
  late final _area = TextEditingController(text: widget.land?.area == null ? '' : Format.qty(widget.land!.area!));
  late final _trees = TextEditingController(text: widget.land?.treeCount?.toString() ?? '');
  late final _soil = TextEditingController(text: widget.land?.soilType);
  late final _location = TextEditingController(text: widget.land?.locationNote);
  late final _notes = TextEditingController(text: widget.land?.notes);
  late String _unit = widget.land?.areaUnit ?? 'ha';
  late String _status = widget.land?.status ?? 'active';
  late String _category = widget.land?.cropCategory ?? 'short_cycle';
  late int? _cropId = widget.land?.cropId;

  List<Crop> _crops = [];
  bool _cropsLoading = true;
  String? _cropsError;
  bool _saving = false;
  Map<String, String> _serverErrors = {};

  bool get _isEdit => widget.land != null;

  @override
  void initState() {
    super.initState();
    _loadCrops();
  }

  @override
  void dispose() {
    for (final c in [_name, _area, _trees, _soil, _location, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCrops() async {
    setState(() {
      _cropsLoading = true;
      _cropsError = null;
    });
    try {
      _crops = await _cropRepo.list();
    } on ApiException catch (e) {
      _cropsError = e.message;
    }
    if (mounted) setState(() => _cropsLoading = false);
  }

  /// Crops of the chosen category. A crop that was hidden later still shows for the garden that uses it.
  List<Crop> get _cropOptions {
    final list = _crops.where((c) => c.category == _category).toList();
    final land = widget.land;
    if (land != null &&
        land.cropId != null &&
        land.cropType != null &&
        land.cropCategory == _category &&
        !list.any((c) => c.id == land.cropId)) {
      list.insert(0, Crop(id: land.cropId!, category: land.cropCategory, name: '${land.cropType} (đã ẩn)'));
    }
    return list;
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
      'crop_id': _cropId, // the server copies the crop name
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
      final details = e.fieldErrors.values.take(2).join('\n');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(details.isEmpty ? e.message : '${e.message}\n$details')));
    } catch (e, st) {
      debugPrint('Lưu vườn thất bại: $e\n$st');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Lỗi: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _cropField() {
    if (_cropsLoading) {
      return const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: LinearProgressIndicator());
    }
    if (_cropsError != null) {
      return Row(children: [
        Expanded(child: Text('Không tải được danh sách cây trồng: $_cropsError')),
        TextButton(onPressed: _loadCrops, child: const Text('Thử lại')),
      ]);
    }
    final options = _cropOptions;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      DropdownButtonFormField<int>(
        value: options.any((c) => c.id == _cropId) ? _cropId : null,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Loại cây trồng *'),
        items: [for (final c in options) DropdownMenuItem(value: c.id, child: Text(c.name))],
        onChanged: (v) => setState(() => _cropId = v),
        validator: (v) => (options.isNotEmpty && v == null) ? 'Vui lòng chọn loại cây trồng' : _serverErrors['crop_id'],
      ),
      if (options.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Nhóm này chưa có loại cây nào. Hãy liên hệ quản trị viên để thêm.'),
        ),
    ]);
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
              decoration: const InputDecoration(labelText: 'Tên mảnh đất *'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Vui lòng nhập tên mảnh đất' : _serverErrors['name'],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Nhóm cây trồng'),
              items: cropCategoryLabels.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => setState(() {
                _category = v!;
                _cropId = null; // each category has its own crops
              }),
            ),
            const SizedBox(height: 12),
            _cropField(),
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
