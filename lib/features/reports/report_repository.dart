import '../../core/api_client.dart';
import 'report_models.dart';

class ReportRepository {
  final ApiClient _api = ApiClient.instance;

  /// Years that have data for this garden, newest first.
  Future<List<int>> years(int landId) async {
    final res = await _api.get('/lands/$landId/years') as Map<String, dynamic>;
    return (res['years'] as List).map((e) => e is int ? e : int.parse(e.toString())).toList();
  }

  Future<YearSummary> summary(int landId, int year) async =>
      YearSummary.fromJson(await _api.get('/lands/$landId/summary', query: {'year': '$year'}) as Map<String, dynamic>);
}
