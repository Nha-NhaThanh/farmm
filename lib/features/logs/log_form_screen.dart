import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'dynamic_log_form.dart';
import 'log_editors.dart';
import 'log_models.dart';
import 'log_repository.dart';
import 'photo_section.dart';
import 'voice/slu_client.dart';
import 'voice/slu_config.dart';
import 'voice/voice_recorder_panel.dart';

/// Tạo mới (log == null) hoặc chỉnh sửa (log != null) một nhật ký.
/// Khi lưu/xóa xong sẽ trả về NĂM của nhật ký (int) để màn hình trước tải lại.
class LogFormScreen extends StatefulWidget {
  final int landId;
  final LogType type;
  final ActivityLog? log;

  /// Năm đang xem: ngày mặc định của nhật ký mới sẽ nằm trong năm này.
  final int? initialYear;

  const LogFormScreen({
    super.key,
    required this.landId,
    required this.type,
    this.log,
    this.initialYear,
  });

  @override
  State<LogFormScreen> createState() => _LogFormScreenState();
}

class _LogFormScreenState extends State<LogFormScreen> {
  static const _unitHints = {
    'area': 'm2',
    'bed': 'luống',
    'row': 'hàng',
    'tree_count': 'cây',
    'tree_group': 'cây',
  };

  final _repo = LogRepository();
  final _commonKey = GlobalKey<FormState>();
  final _dynKey = GlobalKey<DynamicLogFormState>();
  final _matKey = GlobalKey<MaterialsEditorState>();
  final _costKey = GlobalKey<CostsEditorState>();
  final _harvestKey = GlobalKey<HarvestLinesEditorState>();
  final _photos = PhotoController();

  late String _date = widget.log?.logDate ?? _defaultDate();
  late TimeOfDay? _time = _parseTime(widget.log?.logTime);
  late String? _endDate = widget.log?.endDate;
  late String _scopeType = widget.log?.scopeType ?? 'whole_land';
  late final _scopeValue = TextEditingController(
      text: widget.log?.scopeValue == null ? '' : Format.qty(widget.log!.scopeValue!));
  late final _scopeUnit = TextEditingController(text: widget.log?.scopeUnit ?? '');
  late final _scopeNote = TextEditingController(text: widget.log?.scopeNote ?? '');
  late final _workers = TextEditingController(text: widget.log?.workerCount?.toString() ?? '');
  late final _personnel = TextEditingController(text: widget.log?.personnelNote ?? '');
  late final _notes = TextEditingController(text: widget.log?.notes ?? '');
  late String _source = widget.log?.inputSource ?? 'manual';
  late String? _transcript = widget.log?.transcript;
  late Map<String, dynamic> _dynData = Map<String, dynamic>.from(widget.log?.data ?? const {});
  bool _saving = false;

  bool get _isEdit => widget.log != null;

  String _defaultDate() {
    final now = DateTime.now();
    final y = widget.initialYear;
    return (y == null || y == now.year) ? Format.date(now) : Format.date(DateTime(y, 1, 1));
  }

  static TimeOfDay? _parseTime(String? s) {
    if (s == null || s.length < 5) return null;
    final h = int.tryParse(s.substring(0, 2));
    final m = int.tryParse(s.substring(3, 5));
    return (h == null || m == null) ? null : TimeOfDay(hour: h, minute: m);
  }

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    for (final c in [_scopeValue, _scopeUnit, _scopeNote, _workers, _personnel, _notes]) {
      c.dispose();
    }
    _photos.dispose();
    super.dispose();
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _pickDate({required bool end}) async {
    final start = DateTime.tryParse(_date) ?? DateTime.now();
    final current = end ? (DateTime.tryParse(_endDate ?? '') ?? start) : start;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: end ? start : DateTime(2000),
      lastDate: DateTime(2100),
      helpText: end ? 'Chọn ngày kết thúc' : 'Chọn ngày',
      cancelText: 'Hủy',
      confirmText: 'Xác nhận',
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _endDate = Format.date(picked);
      } else {
        _date = Format.date(picked);
        if (_endDate != null && _endDate!.compareTo(_date) < 0) _endDate = null;
      }
    });
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay.now());
    if (t != null) setState(() => _time = t);
  }

  void _onScopeType(String v) {
    final previousHint = _unitHints[_scopeType];
    setState(() {
      _scopeType = v;
      final u = _scopeUnit.text.trim();
      if (u.isEmpty || u == previousHint) _scopeUnit.text = _unitHints[v] ?? '';
    });
  }

  /// Mô hình giọng nói trả về: điền vào toàn bộ các phần của biểu mẫu.
  void _applyVoice(VoiceResult r) {
    // 1. Trường chuyên biệt
    _dynKey.currentState?.setValues(r.values);

    // 2. Danh sách vật tư, sản lượng, chi phí
    if (r.materials.isNotEmpty) {
      _matKey.currentState?.setFromVoice(r.materials);
    }
    if (widget.type.isHarvest && r.harvestLines.isNotEmpty) {
      _harvestKey.currentState?.setFromVoice(r.harvestLines);
    }
    if (r.costs.isNotEmpty) {
      _costKey.currentState?.setFromVoice(r.costs);
    }

    // 3. Thông tin chung (ngày, giờ, phạm vi, số nhân công, ghi chú)
    final c = r.common;
    setState(() {
      _source = 'voice';
      _transcript = r.transcript.isEmpty ? null : r.transcript;
      _dynData = {..._dynData, ...r.values};

      if (r.logDate != null) _date = r.logDate!;

      final parsedTime = _parseTime(c['log_time']?.toString());
      if (parsedTime != null) _time = parsedTime;

      final sType = c['scope_type']?.toString();
      if (sType != null && scopeTypeLabels.containsKey(sType)) {
        _scopeType = sType;
        if (_scopeUnit.text.trim().isEmpty && _unitHints.containsKey(sType)) {
          _scopeUnit.text = _unitHints[sType]!;
        }
      }
      if (c['scope_value'] is num) {
        _scopeValue.text = Format.qty(c['scope_value'] as num);
      }
      if (c['scope_unit'] != null) {
        _scopeUnit.text = c['scope_unit'].toString();
      }
      if (c['scope_note'] != null) {
        _scopeNote.text = c['scope_note'].toString();
      }
      if (c['worker_count'] != null) {
        _workers.text = c['worker_count'].toString();
      }
      if (c['personnel_note'] != null) {
        _personnel.text = c['personnel_note'].toString();
      }
      if (c['notes'] != null && _notes.text.trim().isEmpty) {
        _notes.text = c['notes'].toString();
      }
    });
  }

  Future<void> _save() async {
    final checks = <bool>[
      _commonKey.currentState?.validate() ?? true,
      _dynKey.currentState?.validate() ?? true,
      _matKey.currentState?.validate() ?? true,
      _costKey.currentState?.validate() ?? true,
      if (widget.type.isHarvest) _harvestKey.currentState?.validate() ?? true,
    ];
    if (!checks.every((ok) => ok)) {
      _snack('Vui lòng kiểm tra lại các trường được đánh dấu.');
      return;
    }
    if (_endDate != null && _endDate!.compareTo(_date) < 0) {
      _snack('Ngày kết thúc không được trước ngày bắt đầu.');
      return;
    }

    final wholeLand = _scopeType == 'whole_land';
    String? clean(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

    final body = <String, dynamic>{
      'log_type': widget.type.code,
      'log_date': _date,
      'log_time': _time == null ? null : _hhmm(_time!),
      'end_date': _endDate,
      'scope_type': _scopeType,
      'scope_value': wholeLand ? null : Format.parse(_scopeValue.text),
      'scope_unit': wholeLand ? null : clean(_scopeUnit),
      'scope_note': wholeLand ? null : clean(_scopeNote),
      'worker_count': int.tryParse(_workers.text.trim()),
      'personnel_note': clean(_personnel),
      'notes': clean(_notes),
      'data': _dynKey.currentState?.collect() ?? <String, dynamic>{},
      'materials': _matKey.currentState?.collect() ?? <Map<String, dynamic>>[],
      'costs': _costKey.currentState?.collect() ?? <Map<String, dynamic>>[],
      if (widget.type.isHarvest)
        'harvest_lines': _harvestKey.currentState?.collect() ?? <Map<String, dynamic>>[],
    'input_source': _source,
    if (_transcript != null) 'transcript': _transcript,
    };

    setState(() => _saving = true);
    try {
    final saved = _isEdit
    ? await _repo.update(widget.log!.id, body)
        : await _repo.create(widget.landId, body);

    var failed = 0;
    for (final x in _photos.pending) {
    try {
    await _repo.uploadPhoto(saved.id, x.path);
    } catch (_) {
    failed++;
    }
    }
    if (failed > 0) {
    _snack('Đã lưu nhật ký nhưng $failed ảnh chưa tải lên được. Hãy mở lại nhật ký để thêm ảnh.');
    }
    if (mounted) Navigator.pop<int>(context, saved.logYear);
    } on ApiException catch (e) {
    _dynKey.currentState?.setServerErrors(e.fieldErrors);
    final details = e.fieldErrors.entries.take(3).map((x) => '${x.key}: ${x.value}').join('\n');
    _snack(details.isEmpty ? e.message : '${e.message}\n$details');
    } catch (e, st) {
    debugPrint('Lưu nhật ký thất bại: $e\n$st');
    _snack('Lỗi: $e');
    } finally {
    if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa nhật ký này?'),
        content: const Text('Vật tư, chi phí, sản lượng và hình ảnh của nhật ký cũng sẽ bị xóa. Thao tác này không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.delete(widget.log!.id);
      if (mounted) Navigator.pop<int>(context, widget.log!.logYear);
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Widget _dateCard() {
    final harvest = widget.type.isHarvest;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            Expanded(
              flex: 3,
              child: InkWell(
                onTap: () => _pickDate(end: false),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Ngày *', suffixIcon: Icon(Icons.calendar_today)),
                  child: Text(_date),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: InkWell(
                onTap: _pickTime,
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Giờ',
                    suffixIcon: _time == null
                        ? const Icon(Icons.access_time)
                        : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _time = null)),
                  ),
                  child: Text(_time == null ? '--:--' : _hhmm(_time!)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _pickDate(end: true),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: harvest ? 'Ngày kết thúc đợt thu hoạch (nếu kéo dài nhiều ngày)' : 'Ngày kết thúc (nếu làm nhiều ngày)',
                suffixIcon: _endDate == null
                    ? const Icon(Icons.event)
                    : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _endDate = null)),
              ),
              child: Text(_endDate ?? 'Không có'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _scopeAndPeopleCard() {
    final theme = Theme.of(context);
    final showValue = const {'area', 'bed', 'row', 'tree_count', 'tree_group'}.contains(_scopeType);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _commonKey,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Phạm vi công việc', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _scopeType,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Đối tượng thực hiện'),
              items: scopeTypeLabels.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (v) => _onScopeType(v ?? _scopeType),
            ),
            if (showValue) ...[
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _scopeValue,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Số lượng / diện tích'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? null
                        : ((Format.parse(v) ?? -1) < 0 ? 'Nhập một số' : null),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(controller: _scopeUnit, decoration: const InputDecoration(labelText: 'Đơn vị')),
                ),
              ]),
            ],
            if (_scopeType != 'whole_land') ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _scopeNote,
                decoration: const InputDecoration(labelText: 'Vị trí cụ thể (VD: Luống A3, Hàng 4-6, Cây số 12)'),
              ),
            ],
            const Divider(height: 28),
            Text('Nhân sự', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            TextFormField(
              controller: _workers,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Số người tham gia'),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = int.tryParse(v.trim());
                return (n == null || n < 0 || n > 65535) ? 'Nhập số nguyên' : null;
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _personnel,
              decoration: const InputDecoration(labelText: 'Người thực hiện / ghi chú nhân sự'),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = widget.type;
    return Scaffold(
      appBar: AppBar(
        title: Text('${_isEdit ? 'Chỉnh sửa' : 'Tạo mới'}: ${type.name}'),
        actions: [
          if (_isEdit)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xóa nhật ký', onPressed: _delete),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (SluConfig.enabled) VoiceRecorderPanel(type: type, onResult: _applyVoice),
            _dateCard(),
            const SizedBox(height: 12),
            _scopeAndPeopleCard(),
            if (type.fields.isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Thông tin chi tiết', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    DynamicLogForm(key: _dynKey, fields: type.fields, initial: _dynData),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 12),
            MaterialsEditor(key: _matKey, initial: widget.log?.materials ?? const [], required: type.materialsRequired),
            if (type.isHarvest) ...[
              const SizedBox(height: 12),
              HarvestLinesEditor(key: _harvestKey, initial: widget.log?.harvestLines ?? const []),
            ],
            const SizedBox(height: 12),
            CostsEditor(key: _costKey, initial: widget.log?.costs ?? const []),
            const SizedBox(height: 12),
            PhotoSection(controller: _photos, existing: widget.log?.attachments ?? const []),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Ghi chú', alignLabelWithHint: true, border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Lưu'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}