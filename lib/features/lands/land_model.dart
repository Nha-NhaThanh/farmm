int _toInt(dynamic v) => v is int ? v : int.parse(v.toString());
double? _toDouble(dynamic v) => v == null ? null : double.tryParse(v.toString());

class Land {
  final int id;
  final String name;
  final String cropCategory; // short_cycle | perennial_tree
  final int? cropId; // crop from the catalog (null for gardens created before the catalog)
  final String? cropType; // crop name, copied from the catalog by the server
  final double? area;
  final String areaUnit;
  final int? treeCount;
  final String? soilType;
  final String? locationNote;
  final String status;
  final String? notes;

  const Land({
    required this.id,
    required this.name,
    this.cropCategory = 'short_cycle',
    this.cropId,
    this.cropType,
    this.area,
    this.areaUnit = 'ha',
    this.treeCount,
    this.soilType,
    this.locationNote,
    this.status = 'active',
    this.notes,
  });

  factory Land.fromJson(Map<String, dynamic> j) => Land(
        id: _toInt(j['id']),
        name: j['name'] as String,
        cropCategory: (j['crop_category'] ?? 'short_cycle') as String,
        cropId: j['crop_id'] == null ? null : int.tryParse(j['crop_id'].toString()),
        cropType: j['crop_type'] as String?,
        area: _toDouble(j['area']),
        areaUnit: (j['area_unit'] ?? 'ha') as String,
        treeCount: j['tree_count'] == null ? null : int.tryParse(j['tree_count'].toString()),
        soilType: j['soil_type'] as String?,
        locationNote: j['location_note'] as String?,
        status: (j['status'] ?? 'active') as String,
        notes: j['notes'] as String?,
      );

  bool get isPerennial => cropCategory == 'perennial_tree';
  String get categoryLabel => isPerennial ? 'Cây ăn trái lâu năm' : 'Cây ngắn ngày';

  String get areaLabel {
    final a = area;
    if (a == null) return '-';
    return '${a.toStringAsFixed(a % 1 == 0 ? 0 : 2)} $areaUnit';
  }
}
