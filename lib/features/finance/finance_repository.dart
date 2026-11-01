import '../../core/api_client.dart';
import 'finance_models.dart';

double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);

class FinanceRepository {
  final ApiClient _api = ApiClient.instance;

  Future<(List<Sale>, SalesTotals)> sales(int landId, int year) async {
    final res = await _api.get('/lands/$landId/sales', query: {'year': '$year'}) as Map<String, dynamic>;
    final t = res['totals'] as Map<String, dynamic>;
    return (
      (res['data'] as List).map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList(),
      SalesTotals(int.tryParse(t['count'].toString()) ?? 0, _d(t['sales_amount']), _d(t['amount_paid']), _d(t['outstanding'])),
    );
  }

  Future<Sale> createSale(int landId, Map<String, dynamic> body) async =>
      Sale.fromJson(await _api.post('/lands/$landId/sales', body) as Map<String, dynamic>);

  Future<Sale> updateSale(int id, Map<String, dynamic> body) async =>
      Sale.fromJson(await _api.put('/sales/$id', body) as Map<String, dynamic>);

  Future<void> deleteSale(int id) => _api.delete('/sales/$id');

  Future<(List<OtherIncome>, double)> incomes(int landId, int year) async {
    final res = await _api.get('/lands/$landId/other-income', query: {'year': '$year'}) as Map<String, dynamic>;
    return (
      (res['data'] as List).map((e) => OtherIncome.fromJson(e as Map<String, dynamic>)).toList(),
      _d(res['total']),
    );
  }

  Future<OtherIncome> createIncome(int landId, Map<String, dynamic> body) async =>
      OtherIncome.fromJson(await _api.post('/lands/$landId/other-income', body) as Map<String, dynamic>);

  Future<OtherIncome> updateIncome(int id, Map<String, dynamic> body) async =>
      OtherIncome.fromJson(await _api.put('/other-income/$id', body) as Map<String, dynamic>);

  Future<void> deleteIncome(int id) => _api.delete('/other-income/$id');
}
