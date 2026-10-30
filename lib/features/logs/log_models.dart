import 'package:flutter/material.dart';

int _toInt(dynamic v) => v is int ? v : int.parse(v.toString());

/// One input of a log form, as defined in the database (table log_fields).
class LogField {
  final String key;
  final String label;
  final String type; // text | textarea | number | date | select | boolean
  final List<String>? options;
  final String? unit;
  final bool required;
  final String? sttHint; // reserved for future voice input

  const LogField({
    required this.key,
    required this.label,
    required this.type,
    this.options,
    this.unit,
    this.required = false,
    this.sttHint,
  });

  factory LogField.fromJson(Map<String, dynamic> j) => LogField(
        key: j['field_key'] as String,
        label: j['label'] as String,
        type: j['field_type'] as String,
        options: j['options'] == null
            ? null
            : (j['options'] as List).map((e) => e.toString()).toList(),
        unit: j['unit'] as String?,
        required: j['is_required'] == true || j['is_required'] == 1,
        sttHint: j['stt_hint'] as String?,
      );
}

/// A kind of log (planting, weeding, harvest, ...) with its form fields.
class LogType {
  final int id;
  final String code;
  final String name;
  final String? icon;
  final List<LogField> fields;

  const LogType({
    required this.id,
    required this.code,
    required this.name,
    this.icon,
    this.fields = const [],
  });

  factory LogType.fromJson(Map<String, dynamic> j) => LogType(
        id: _toInt(j['id']),
        code: j['code'] as String,
        name: j['name'] as String,
        icon: j['icon'] as String?,
        fields: ((j['fields'] ?? []) as List)
            .map((f) => LogField.fromJson(f as Map<String, dynamic>))
            .toList(),
      );

  IconData get iconData => switch (icon) {
        'grass' => Icons.grass,
        'content_cut' => Icons.content_cut,
        'agriculture' => Icons.agriculture,
        'water_drop' => Icons.water_drop,
        _ => Icons.event_note,
      };
}

class ActivityLog {
  final int id;
  final int landId;
  final String typeCode;
  final String typeName;
  final String logDate; // yyyy-MM-dd
  final Map<String, dynamic> data;
  final String inputSource;
  final String? transcript;

  const ActivityLog({
    required this.id,
    required this.landId,
    required this.typeCode,
    required this.typeName,
    required this.logDate,
    required this.data,
    this.inputSource = 'manual',
    this.transcript,
  });

  factory ActivityLog.fromJson(Map<String, dynamic> j) => ActivityLog(
        id: _toInt(j['id']),
        landId: _toInt(j['land_id']),
        typeCode: j['type_code'] as String,
        typeName: j['type_name'] as String,
        logDate: j['log_date'] as String,
        // PHP encodes an empty array as [] instead of {}
        data: j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : <String, dynamic>{},
        inputSource: (j['input_source'] ?? 'manual') as String,
        transcript: j['transcript'] as String?,
      );
}
