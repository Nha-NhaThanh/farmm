import '../../core/api_client.dart';
import 'log_models.dart';

class LogRepository {
  final ApiClient _api = ApiClient.instance;
  static List<LogType>? _typesCache; // form definitions rarely change

  Future<List<LogType>> types({bool refresh = false}) async {
    if (!refresh && _typesCache != null) return _typesCache!;
    final res = await _api.get('/log-types') as Map<String, dynamic>;
    return _typesCache = (res['data'] as List)
        .map((e) => LogType.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<ActivityLog>> list(int landId, {String? typeCode}) async {
    final res = await _api.get('/lands/$landId/logs', query: {
      'limit': '100',
      if (typeCode != null) 'type': typeCode,
    }) as Map<String, dynamic>;
    return (res['data'] as List)
        .map((e) => ActivityLog.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ActivityLog> create(int landId, Map<String, dynamic> body) async =>
      ActivityLog.fromJson(await _api.post('/lands/$landId/logs', body) as Map<String, dynamic>);

  Future<ActivityLog> update(int logId, Map<String, dynamic> body) async =>
      ActivityLog.fromJson(await _api.put('/logs/$logId', body) as Map<String, dynamic>);

  Future<void> delete(int logId) => _api.delete('/logs/$logId');
}
