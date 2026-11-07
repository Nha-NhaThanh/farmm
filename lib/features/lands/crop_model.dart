/// A crop from the catalog managed by administrators (e.g. Cải xanh, Nhãn).
class Crop {
  final int id;
  final String category; // short_cycle | perennial_tree
  final String name;

  const Crop({required this.id, required this.category, required this.name});

  factory Crop.fromJson(Map<String, dynamic> j) => Crop(
        id: int.parse(j['id'].toString()),
        category: j['category'] as String,
        name: j['name'] as String,
      );
}

/// Names of the two crop categories (the codes are stored in the database).
const Map<String, String> cropCategoryLabels = {
  'short_cycle': 'Cây ngắn ngày (rau màu...)',
  'perennial_tree': 'Cây ăn trái lâu năm',
};
