import 'package:flutter/material.dart';

int _toInt(dynamic v) => v is int ? v : int.parse(v.toString());
num? _num(dynamic v) => v == null ? null : (v is num ? v : num.tryParse(v.toString()));

const Map<String, String> scopeTypeLabels = {
  'whole_land': 'Toàn vườn',
  'area': 'Diện tích',
  'bed': 'Luống',
  'row': 'Hàng',
  'tree_count': 'Số lượng cây',
  'tree_group': 'Nhóm cây',
  'single_tree': 'Cây riêng lẻ',
};

const Map<String, String> costCategoryLabels = {
  'labor': 'Nhân công',
  'equipment_rental': 'Thuê thiết bị',
  'fuel': 'Nhiên liệu',
  'other': 'Khác',
};

const Map<String, String> harvestKindLabels = {
  'standard': 'Đạt chuẩn thương phẩm',
  'rejected': 'Loại bỏ',
  'loss': 'Hao hụt',
};

/// One specialized input of a log form, defined in the database (log_fields).
class LogField {
  final String key;
  final String label;
  final String type; // text | textarea | number | date | select | multiselect | boolean
  final List<String>? options;
  final String? unit;
  final bool required;
  final String? sttHint;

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
        options: j['options'] == null ? null : (j['options'] as List).map((e) => e.toString()).toList(),
        unit: j['unit'] as String?,
        required: j['is_required'] == true || j['is_required'] == 1,
        sttHint: j['stt_hint'] as String?,
      );
}

class LogType {
  final int id;
  final String code;
  final String name;
  final String? description;
  final String? icon;
  final bool isHarvest;
  final bool materialsRequired;
  final List<LogField> fields;

  const LogType({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    this.icon,
    this.isHarvest = false,
    this.materialsRequired = false,
    this.fields = const [],
  });

  factory LogType.fromJson(Map<String, dynamic> j) => LogType(
        id: _toInt(j['id']),
        code: j['code'] as String,
        name: j['name'] as String,
        description: j['description'] as String?,
        icon: j['icon'] as String?,
        isHarvest: j['is_harvest'] == true || j['is_harvest'] == 1,
        materialsRequired: j['materials_required'] == true,
        fields: ((j['fields'] ?? []) as List).map((f) => LogField.fromJson(f as Map<String, dynamic>)).toList(),
      );

  IconData get iconData => switch (icon) {
        'grass' => Icons.grass,
        'content_cut' => Icons.content_cut,
        'agriculture' => Icons.agriculture,
        'water_drop' => Icons.water_drop,
        'bug_report' => Icons.bug_report,
        'visibility' => Icons.visibility,
        'park' => Icons.park,
        _ => Icons.event_note,
      };
}

class MaterialItem {
  final String name;
  final String? details;
  final num? quantity;
  final String? unit;
  final num? cost;
  const MaterialItem({required this.name, this.details, this.quantity, this.unit, this.cost});

  factory MaterialItem.fromJson(Map<String, dynamic> j) => MaterialItem(
        name: j['name'] as String,
        details: j['details'] as String?,
        quantity: _num(j['quantity']),
        unit: j['unit'] as String?,
        cost: _num(j['cost']),
      );
}

class CostItem {
  final String category;
  final String? description;
  final num amount;
  const CostItem({required this.category, this.description, required this.amount});

  factory CostItem.fromJson(Map<String, dynamic> j) => CostItem(
        category: j['category'] as String,
        description: j['description'] as String?,
        amount: _num(j['amount']) ?? 0,
      );
}

class HarvestLine {
  final String? gradeName;
  final String kind; // standard | rejected | loss
  final num quantity;
  final String unit;
  const HarvestLine({this.gradeName, this.kind = 'standard', required this.quantity, required this.unit});

  factory HarvestLine.fromJson(Map<String, dynamic> j) => HarvestLine(
        gradeName: j['grade_name'] as String?,
        kind: (j['kind'] ?? 'standard') as String,
        quantity: _num(j['quantity']) ?? 0,
        unit: (j['unit'] ?? '') as String,
      );
}

class Attachment {
  final int id;
  final String url; // relative to the API base, e.g. /attachments/5
  final String? originalName;
  final String mimeType;
  final int sizeBytes;
  final String? caption;
  const Attachment({
    required this.id,
    required this.url,
    this.originalName,
    this.mimeType = 'image/jpeg',
    this.sizeBytes = 0,
    this.caption,
  });

  factory Attachment.fromJson(Map<String, dynamic> j) => Attachment(
        id: _toInt(j['id']),
        url: j['url'] as String,
        originalName: j['original_name'] as String?,
        mimeType: (j['mime_type'] ?? 'image/jpeg') as String,
        sizeBytes: j['size_bytes'] == null ? 0 : _toInt(j['size_bytes']),
        caption: j['caption'] as String?,
      );
}

class ActivityLog {
  final int id;
  final int landId;
  final String typeCode;
  final String typeName;
  final bool isHarvest;
  final String logDate; // yyyy-MM-dd
  final String? logTime; // HH:mm:ss
  final String? endDate;
  final int logYear;
  final String scopeType;
  final num? scopeValue;
  final String? scopeUnit;
  final String? scopeNote;
  final int? workerCount;
  final String? personnelNote;
  final String? notes;
  final Map<String, dynamic> data;
  final List<MaterialItem> materials;
  final List<CostItem> costs;
  final List<HarvestLine> harvestLines;
  final List<Attachment> attachments;
  final String inputSource;
  final String? transcript;

  const ActivityLog({
    required this.id,
    required this.landId,
    required this.typeCode,
    required this.typeName,
    required this.isHarvest,
    required this.logDate,
    this.logTime,
    this.endDate,
    required this.logYear,
    this.scopeType = 'whole_land',
    this.scopeValue,
    this.scopeUnit,
    this.scopeNote,
    this.workerCount,
    this.personnelNote,
    this.notes,
    this.data = const {},
    this.materials = const [],
    this.costs = const [],
    this.harvestLines = const [],
    this.attachments = const [],
    this.inputSource = 'manual',
    this.transcript,
  });

  factory ActivityLog.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        ((j[key] ?? []) as List).map((e) => f(e as Map<String, dynamic>)).toList();

    return ActivityLog(
      id: _toInt(j['id']),
      landId: _toInt(j['land_id']),
      typeCode: j['type_code'] as String,
      typeName: j['type_name'] as String,
      isHarvest: j['is_harvest'] == true || j['is_harvest'] == 1,
      logDate: j['log_date'] as String,
      logTime: j['log_time'] as String?,
      endDate: j['end_date'] as String?,
      logYear: _toInt(j['log_year']),
      scopeType: (j['scope_type'] ?? 'whole_land') as String,
      scopeValue: _num(j['scope_value']),
      scopeUnit: j['scope_unit'] as String?,
      scopeNote: j['scope_note'] as String?,
      workerCount: j['worker_count'] == null ? null : _toInt(j['worker_count']),
      personnelNote: j['personnel_note'] as String?,
      notes: j['notes'] as String?,
      // PHP encodes an empty array as [] instead of {}
      data: j['data'] is Map ? Map<String, dynamic>.from(j['data'] as Map) : <String, dynamic>{},
      materials: list('materials', MaterialItem.fromJson),
      costs: list('costs', CostItem.fromJson),
      harvestLines: list('harvest_lines', HarvestLine.fromJson),
      attachments: list('attachments', Attachment.fromJson),
      inputSource: (j['input_source'] ?? 'manual') as String,
      transcript: j['transcript'] as String?,
    );
  }

  /// "07:30" (or null)
  String? get timeShort => (logTime == null || logTime!.length < 5) ? null : logTime!.substring(0, 5);

  double get totalCost {
    var t = 0.0;
    for (final m in materials) {
      t += (m.cost ?? 0).toDouble();
    }
    for (final c in costs) {
      t += c.amount.toDouble();
    }
    return t;
  }
}
