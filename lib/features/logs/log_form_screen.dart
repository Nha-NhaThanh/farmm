// import 'package:flutter/material.dart';
//
// import '../../core/api_client.dart';
// import 'dynamic_log_form.dart';
// import 'log_models.dart';
// import 'log_repository.dart';
// import 'voice_input_service.dart';
//
// /// Create (log == null) or edit (log != null) an activity log. Pops `true` when changed.
// class LogFormScreen extends StatefulWidget {
//   final int landId;
//   final LogType type;
//   final ActivityLog? log;
//   final VoiceInputService? voice; // null until speech-to-text is implemented
//
//   const LogFormScreen({
//     super.key,
//     required this.landId,
//     required this.type,
//     this.log,
//     this.voice,
//   });
//
//   @override
//   State<LogFormScreen> createState() => _LogFormScreenState();
// }
//
// class _LogFormScreenState extends State<LogFormScreen> {
//   final _repo = LogRepository();
//   final _formKey = GlobalKey<DynamicLogFormState>();
//
//   late String _date = widget.log?.logDate ?? DateTime.now().toIso8601String().substring(0, 10);
//   late String _source = widget.log?.inputSource ?? 'manual';
//   String? _transcript;
//   bool _saving = false;
//
//   bool get _isEdit => widget.log != null;
//
//   void _snack(String m) {
//     if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
//   }
//
//   Future<void> _pickDate() async {
//     final picked = await showDatePicker(
//       context: context,
//       initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
//       firstDate: DateTime(2000),
//       lastDate: DateTime(2100),
//     );
//     if (picked != null) setState(() => _date = picked.toIso8601String().substring(0, 10));
//   }
//
//   Future<void> _fillByVoice() async {
//     try {
//       final r = await widget.voice!.fillForm(widget.type);
//       if (r == null) return;
//       _formKey.currentState?.setValues(r.values);
//       setState(() {
//         _source = 'voice';
//         _transcript = r.transcript;
//       });
//     } catch (e) {
//       _snack('Lưu giọng nói thất bại: $e');
//     }
//   }
//
//   Future<void> _save() async {
//     final form = _formKey.currentState!;
//     if (!form.validate()) return;
//
//     final body = <String, dynamic>{
//       'log_type': widget.type.code,
//       'log_date': _date,
//       'data': form.collect(),
//       'input_source': _source,
//       if (_transcript != null) 'transcript': _transcript,
//     };
//
//     setState(() => _saving = true);
//     try {
//       if (_isEdit) {
//         await _repo.update(widget.log!.id, body);
//       } else {
//         await _repo.create(widget.landId, body);
//       }
//       if (mounted) Navigator.pop(context, true);
//     } on ApiException catch (e) {
//       form.setServerErrors(e.fieldErrors);
//       _snack(e.message);
//     } catch (e, st) {
//       debugPrint('Lưu thất bại: $e\n$st');
//       _snack('Lỗi: $e');
//     } finally {
//       if (mounted) setState(() => _saving = false);
//     }
//   }
//
//   Future<void> _delete() async {
//     final ok = await showDialog<bool>(
//       context: context,
//       builder: (_) => AlertDialog(
//         title: const Text('Xóa nhật ký này?'),
//         content: const Text('Hành động không thể khôi phục.'),
//         actions: [
//           TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
//           FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
//         ],
//       ),
//     );
//     if (ok != true) return;
//     try {
//       await _repo.delete(widget.log!.id);
//       if (mounted) Navigator.pop(context, true);
//     } on ApiException catch (e) {
//       _snack(e.message);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text('${_isEdit ? 'Chỉnh sửa' : 'Thêm mới'}: ${widget.type.name}'),
//         actions: [
//           if (_isEdit)
//             IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
//         ],
//       ),
//       body: ListView(
//         padding: const EdgeInsets.all(16),
//         children: [
//           if (widget.voice != null) ...[
//             OutlinedButton.icon(
//               onPressed: _fillByVoice,
//               icon: const Icon(Icons.mic),
//               label: const Text('Điền bằng giọng nói'),
//             ),
//             const SizedBox(height: 12),
//           ],
//           InkWell(
//             onTap: _pickDate,
//             child: InputDecorator(
//               decoration: const InputDecoration(
//                 labelText: 'Ngày *',
//                 suffixIcon: Icon(Icons.calendar_today),
//               ),
//               child: Text(_date),
//             ),
//           ),
//           const SizedBox(height: 12),
//           DynamicLogForm(
//             key: _formKey,
//             fields: widget.type.fields,
//             initial: widget.log?.data ?? const {},
//           ),
//           const SizedBox(height: 12),
//           FilledButton(
//             onPressed: _saving ? null : _save,
//             child: _saving
//                 ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
//                 : const Text('Lưu dữ liệu'),
//           ),
//         ],
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import 'dynamic_log_form.dart';
import 'log_models.dart';
import 'log_repository.dart';
import 'voice/slu_client.dart';
import 'voice/slu_config.dart';
import 'voice/voice_recorder_panel.dart';

/// Create (log == null) or edit (log != null) an activity log. Pops `true` when changed.
class LogFormScreen extends StatefulWidget {
  final int landId;
  final LogType type;
  final ActivityLog? log;

  const LogFormScreen({super.key, required this.landId, required this.type, this.log});

  @override
  State<LogFormScreen> createState() => _LogFormScreenState();
}

class _LogFormScreenState extends State<LogFormScreen> {
  final _repo = LogRepository();
  final _formKey = GlobalKey<DynamicLogFormState>();

  late String _date = widget.log?.logDate ?? DateTime.now().toIso8601String().substring(0, 10);
  late String _source = widget.log?.inputSource ?? 'manual';
  late String? _transcript = widget.log?.transcript;
  bool _saving = false;

  bool get _isEdit => widget.log != null;

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked.toIso8601String().substring(0, 10));
  }

  /// Called when the speech model returns: fill the form, the user then reviews and edits.
  void _applyVoice(VoiceResult r) {
    _formKey.currentState?.setValues(r.values);
    setState(() {
      _source = 'voice';
      _transcript = r.transcript.isEmpty ? null : r.transcript;
      if (r.logDate != null) _date = r.logDate!;
    });
  }

  Future<void> _save() async {
    final form = _formKey.currentState!;
    if (!form.validate()) return;

    final body = <String, dynamic>{
      'log_type': widget.type.code,
      'log_date': _date,
      'data': form.collect(),
      'input_source': _source,
      if (_transcript != null) 'transcript': _transcript,
    };

    setState(() => _saving = true);
    try {
      if (_isEdit) {
        await _repo.update(widget.log!.id, body);
      } else {
        await _repo.create(widget.landId, body);
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      form.setServerErrors(e.fieldErrors);
      _snack(e.message);
    } catch (e, st) {
      debugPrint('Save log failed: $e\n$st');
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete this log?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.delete(widget.log!.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${_isEdit ? 'Edit' : 'New'}: ${widget.type.name}'),
        actions: [
          if (_isEdit) IconButton(icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (SluConfig.enabled) VoiceRecorderPanel(type: widget.type, onResult: _applyVoice),
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date *',
                suffixIcon: Icon(Icons.calendar_today),
              ),
              child: Text(_date),
            ),
          ),
          const SizedBox(height: 12),
          DynamicLogForm(
            key: _formKey,
            fields: widget.type.fields,
            initial: widget.log?.data ?? const {},
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

