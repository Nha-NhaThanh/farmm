import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/api_client.dart' show ApiException;
import '../log_models.dart';
import 'slu_config.dart';

class VoiceResult {
  /// Các trường chuyên biệt của từng loại nhật ký (đã lọc theo schema).
  final Map<String, dynamic> values;

  /// Thông tin chung: worker_count, log_time, scope_type, scope_value, scope_unit, scope_note, notes.
  final Map<String, dynamic> common;

  /// Các danh sách chi tiết từ giọng nói.
  final List<Map<String, dynamic>> materials;
  final List<Map<String, dynamic>> harvestLines;
  final List<Map<String, dynamic>> costs;

  final String transcript;
  final String? logDate; // yyyy-MM-dd
  final List<String> ignored;

  const VoiceResult({
    required this.values,
    this.common = const {},
    this.materials = const [],
    this.harvestLines = const [],
    this.costs = const [],
    required this.transcript,
    this.logDate,
    this.ignored = const [],
  });

  /// Tổng số mục đã nhận diện được (dùng để hiển thị thông báo trên UI).
  int get totalFilled =>
      values.length +
          common.length +
          (logDate != null ? 1 : 0) +
          materials.length +
          harvestLines.length +
          costs.length;
}

class SluClient {
  Future<VoiceResult> process({required String audioPath, required LogType type}) async {
    final request = http.MultipartRequest('POST', Uri.parse('${SluConfig.baseUrl}${SluConfig.path}'))
      ..fields['form_type'] = type.code
      ..fields['schema'] = jsonEncode([
        for (final f in type.fields)
          {'key': f.key, 'label': f.label, 'type': f.type, 'options': f.options, 'unit': f.unit},
      ])
      ..files.add(await http.MultipartFile.fromPath(SluConfig.audioField, audioPath));

    http.Response response;
    try {
      final streamed = await request.send().timeout(SluConfig.timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('The speech service took too long. Please try again.');
    } on SocketException {
      throw ApiException('Cannot reach the speech service (${SluConfig.baseUrl}). Check the Wi-Fi and the server.');
    } on http.ClientException {
      throw ApiException('Cannot reach the speech service (${SluConfig.baseUrl}).');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('Speech service error (${response.statusCode}).', statusCode: response.statusCode);
    }

    dynamic body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw ApiException('The speech service returned an invalid response.');
    }
    return _parse(type, body);
  }

  VoiceResult _parse(LogType type, dynamic body) {
    if (body is! Map) throw ApiException('The speech service returned an unexpected response.');
    final root = Map<String, dynamic>.from(body);
    final transcript = (root['transcript'] ?? root['text'] ?? '').toString();

    // 1. Trường chuyên biệt (fields)
    final nested = root['fields'] ?? root['data'] ?? root['result'];
    final rawFields = nested is Map ? Map<String, dynamic>.from(nested) : root;

    final values = <String, dynamic>{};
    final ignored = <String>[];
    for (final f in type.fields) {
      if (!rawFields.containsKey(f.key)) continue;
      final v = rawFields[f.key];
      if (v == null || v.toString().trim().isEmpty) continue;
      final cleaned = _coerce(f, v);
      if (cleaned == null) {
        ignored.add('${f.label}: "$v"');
      } else {
        values[f.key] = cleaned;
      }
    }

    // 2. Thông tin chung (common)
    final rawCommon = root['common'] is Map ? Map<String, dynamic>.from(root['common']) : <String, dynamic>{};
    final common = _parseCommon(rawCommon);

    // 3. Ngày thực hiện (log_date)
    final d = (rawFields['log_date'] ?? rawCommon['log_date'] ?? rawCommon['date'] ?? root['log_date'])
        ?.toString()
        .trim();
    final logDate = (d != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) ? d : null;

    // 4. Các danh sách (lists: materials, harvest_lines, costs)
    final rawLists = root['lists'] is Map ? Map<String, dynamic>.from(root['lists']) : <String, dynamic>{};
    final materials = _parseList(rawLists['materials']);
    final harvestLines = _parseList(rawLists['harvest_lines'] ?? rawLists['yield_lines']);
    final costs = _parseList(rawLists['costs']);

    return VoiceResult(
      values: values,
      common: common,
      materials: materials,
      harvestLines: harvestLines,
      costs: costs,
      transcript: transcript,
      logDate: logDate,
      ignored: ignored,
    );
  }

  Map<String, dynamic> _parseCommon(Map<String, dynamic> raw) {
    final out = <String, dynamic>{};

    // Số nhân công (workers / worker_count)
    final w = raw['worker_count'] ?? raw['workers'];
    if (w != null) {
      final n = w is num ? w.toInt() : int.tryParse(w.toString().trim());
      if (n != null && n > 0) out['worker_count'] = n;
    }

    // Ghi chú nhân sự
    final pNote = raw['personnel_note'] ?? raw['personnel'];
    if (pNote != null && pNote.toString().trim().isNotEmpty) {
      out['personnel_note'] = pNote.toString().trim();
    }

    // Giờ làm (HH:mm)
    final t = (raw['log_time'] ?? raw['time'])?.toString().trim();
    if (t != null && RegExp(r'^\d{1,2}:\d{2}').hasMatch(t)) {
      out['log_time'] = t.length == 4 ? '0$t' : t.substring(0, 5);
    }

    // Phạm vi công việc (hỗ trợ cả dạng phẳng lẫn object lồng 'scope')
    final scopeObj = raw['scope'] is Map ? Map<String, dynamic>.from(raw['scope']) : raw;
    final sType = scopeObj['scope_type'] ?? (raw['scope'] is Map ? scopeObj['type'] : null);
    if (sType != null && sType.toString().trim().isNotEmpty) {
      out['scope_type'] = sType.toString().trim();
    }
    final sVal = scopeObj['scope_value'] ?? (raw['scope'] is Map ? scopeObj['value'] : null);
    if (sVal != null) {
      final numVal = sVal is num ? sVal : num.tryParse(sVal.toString().replaceAll(',', '.').trim());
      if (numVal != null) out['scope_value'] = numVal;
    }
    final sUnit = scopeObj['scope_unit'] ?? (raw['scope'] is Map ? scopeObj['unit'] : null);
    if (sUnit != null && sUnit.toString().trim().isNotEmpty) {
      out['scope_unit'] = sUnit.toString().trim();
    }
    final sNote = scopeObj['scope_note'] ?? (raw['scope'] is Map ? scopeObj['note'] : null);
    if (sNote != null && sNote.toString().trim().isNotEmpty) {
      out['scope_note'] = sNote.toString().trim();
    }

    // Ghi chú chung
    final notes = raw['notes'] ?? raw['note'];
    if (notes != null && notes.toString().trim().isNotEmpty) {
      out['notes'] = notes.toString().trim();
    }

    return out;
  }

  List<Map<String, dynamic>> _parseList(dynamic raw) {
    if (raw is! List) return const [];

    final out = <Map<String, dynamic>>[];

    for (final item in raw) {
      if (item is Map) {
        out.add(Map<String, dynamic>.from(item));
      }
    }

    return out;
  }

  /// Returns a value that is safe for the form field, or null if it does not fit.
  Object? _coerce(LogField f, dynamic v) {
    final s = v.toString().trim();
    switch (f.type) {
      case 'number':
        return v is num ? v : num.tryParse(s.replaceAll(',', '.'));
      case 'select':
        for (final o in f.options ?? const <String>[]) {
          if (o.toLowerCase() == s.toLowerCase()) return o;
        }
        return null;
      case 'boolean':
        if (v is bool) return v;
        if (['true', 'yes', '1'].contains(s.toLowerCase())) return true;
        if (['false', 'no', '0'].contains(s.toLowerCase())) return false;
        return null;
      case 'multiselect':
        final list = v is List ? v : [v];
        final out = <String>[];
        for (final item in list) {
          for (final o in f.options ?? const <String>[]) {
            if (o.toLowerCase() == item.toString().trim().toLowerCase()) out.add(o);
          }
        }
        return out.isEmpty ? null : out;
      case 'date':
        return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) ? s : null;
      default:
        return s;
    }
  }
}