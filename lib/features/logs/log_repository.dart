import '../../core/api_client.dart';
import 'log_models.dart';

class LogRepository {
  final ApiClient _api = ApiClient.instance;
  static List<LogType>? _typesCache; // form definitions rarely change

  Future<List<LogType>> types({bool refresh = false}) async {
    if (!refresh && _typesCache != null) return _typesCache!;
    final res = await _api.get('/log-types') as Map<String, dynamic>;
    return _typesCache = (res['data'] as List).map((e) => LogType.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Logs of one garden. Pass [year] to get that year only.
  Future<List<ActivityLog>> list(int landId, {int? year, String? typeCode}) async {
    final res = await _api.get('/lands/$landId/logs', query: {
      'limit': '100',
      if (year != null) 'year': '$year',
      if (typeCode != null) 'type': typeCode,
    }) as Map<String, dynamic>;
    return (res['data'] as List).map((e) => ActivityLog.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<ActivityLog> create(int landId, Map<String, dynamic> body) async =>
      ActivityLog.fromJson(await _api.post('/lands/$landId/logs', body) as Map<String, dynamic>);

  Future<ActivityLog> update(int logId, Map<String, dynamic> body) async =>
      ActivityLog.fromJson(await _api.put('/logs/$logId', body) as Map<String, dynamic>);

  Future<void> delete(int logId) => _api.delete('/logs/$logId');

  Future<Attachment> uploadPhoto(int logId, String filePath, {String? caption}) async =>
      Attachment.fromJson(await _api.upload('/logs/$logId/attachments', filePath,
          fields: {if (caption != null) 'caption': caption}) as Map<String, dynamic>);

  Future<void> deletePhoto(int attachmentId) => _api.delete('/attachments/$attachmentId');
}
