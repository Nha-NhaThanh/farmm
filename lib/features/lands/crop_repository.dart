import '../../core/api_client.dart';
import 'crop_model.dart';

class CropRepository {
  final ApiClient _api = ApiClient.instance;

  /// Active crops of all categories. Administrators change this list in the admin panel.
  Future<List<Crop>> list() async {
    final res = await _api.get('/crops') as Map<String, dynamic>;
    return (res['data'] as List).map((e) => Crop.fromJson(e as Map<String, dynamic>)).toList();
  }
}
