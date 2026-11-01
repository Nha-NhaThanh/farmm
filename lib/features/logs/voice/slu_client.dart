import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/api_client.dart' show ApiException;
import '../log_models.dart';
import 'slu_config.dart';

class VoiceResult {
  /// Recognised answers, already cleaned: only keys that exist in the form,
  /// numbers as numbers, select values matched to the allowed options.
  final Map<String, dynamic> values;
  final String transcript;
  final String? logDate; // yyyy-MM-dd, if the speaker mentioned a date
  final List<String> ignored; // values the model returned that did not fit a field

  const VoiceResult({
    required this.values,
    required this.transcript,
    this.logDate,
    this.ignored = const [],
  });
}

/// Sends recorded audio to the SLU service and converts its JSON into form values.
///
/// ASSUMED CONTRACT (adjust in this file only if yours differs):
///   POST {baseUrl}{path}   multipart/form-data
///     audio      : the recording (WAV, 16 kHz, mono)
///     form_type  : log type code, e.g. "weeding"
///     schema     : JSON list of the form's fields (key, label, type, options, unit)
///   Response JSON:
///     { "transcript": "...", "fields": { "<field_key>": <value>, ... }, "log_date": "2026-05-01"? }
///   (a flat object {"<field_key>": value} without "fields" is also accepted)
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
    final nested = root['fields'] ?? root['data'] ?? root['result'];
    final raw = nested is Map ? Map<String, dynamic>.from(nested) : root;

    final values = <String, dynamic>{};
    final ignored = <String>[];
    for (final f in type.fields) {
      if (!raw.containsKey(f.key)) continue;
      final v = raw[f.key];
      if (v == null || v.toString().trim().isEmpty) continue;
      final cleaned = _coerce(f, v);
      if (cleaned == null) {
        ignored.add('${f.label}: "$v"');
      } else {
        values[f.key] = cleaned;
      }
    }

    final d = (raw['log_date'] ?? root['log_date'])?.toString().trim();
    final logDate = (d != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) ? d : null;

    return VoiceResult(values: values, transcript: transcript, logDate: logDate, ignored: ignored);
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
