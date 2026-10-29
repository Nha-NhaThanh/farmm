int _toInt(dynamic v) => v is int ? v : int.parse(v.toString());
double? _toDouble(dynamic v) => v == null ? null : double.tryParse(v.toString());

class Land {
  final int id;
  final String name;
  final String? cropType;
  final double? area;
  final String areaUnit;
  final String? soilType;
  final String? locationNote;
  final String status;
  final String? notes;

  const Land({
    required this.id,
    required this.name,
    this.cropType,
    this.area,
    this.areaUnit = 'ha',
    this.soilType,
    this.locationNote,
    this.status = 'active',
    this.notes,
  });

  factory Land.fromJson(Map<String, dynamic> j) => Land(
        id: _toInt(j['id']),
        name: j['name'] as String,
        cropType: j['crop_type'] as String?,
        area: _toDouble(j['area']),
        areaUnit: (j['area_unit'] ?? 'ha') as String,
        soilType: j['soil_type'] as String?,
        locationNote: j['location_note'] as String?,
        status: (j['status'] ?? 'active') as String,
        notes: j['notes'] as String?,
      );

  String get areaLabel {
    final a = area;
    if (a == null) return '-';
    return '${a.toStringAsFixed(a % 1 == 0 ? 0 : 2)} $areaUnit';
  }
}
