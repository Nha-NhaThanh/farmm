import '../../core/api_client.dart';
import 'land_model.dart';

class LandRepository {
  final ApiClient _api = ApiClient.instance;

  /// The user's gardens. Pass [cropId] and/or [category] to filter them.
  Future<List<Land>> list({int? cropId, String? category}) async {
    final res = await _api.get('/lands', query: {
      if (cropId != null) 'crop_id': '$cropId',
      if (category != null) 'category': category,
    }) as Map<String, dynamic>;
    return (res['data'] as List).map((e) => Land.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Land> get(int id) async => Land.fromJson(await _api.get('/lands/$id') as Map<String, dynamic>);

  Future<Land> create(Map<String, dynamic> body) async =>
      Land.fromJson(await _api.post('/lands', body) as Map<String, dynamic>);

  Future<Land> update(int id, Map<String, dynamic> body) async =>
      Land.fromJson(await _api.put('/lands/$id', body) as Map<String, dynamic>);

  Future<void> delete(int id) => _api.delete('/lands/$id');
}
