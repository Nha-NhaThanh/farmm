double _d(dynamic v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
int _i(dynamic v) => v == null ? 0 : (v is int ? v : int.tryParse(v.toString()) ?? 0);

class ProductionRow {
  final String unit;
  final double total, standard, rejected, loss;
  final double? commercialShare;
  const ProductionRow(this.unit, this.total, this.standard, this.rejected, this.loss, this.commercialShare);
}

class SalesRow {
  final String unit;
  final double quantitySold, salesAmount, amountPaid, outstanding;
  const SalesRow(this.unit, this.quantitySold, this.salesAmount, this.amountPaid, this.outstanding);
}

class CostSlice {
  final String label; // category key or log type name
  final String? group; // production | harvest (log types only)
  final double amount;
  const CostSlice(this.label, this.group, this.amount);
}

/// The report of ONE garden for ONE year.
class YearSummary {
  final int year;
  final List<ProductionRow> production;
  final List<SalesRow> sales;
  final double revenueSales, revenueOther, revenueTotal;
  final double expProduction, expHarvesting, expTotal;
  final List<CostSlice> byCategory, byLogType;
  final double outstanding, profit;
  final int logs, harvests, salesCount;

  const YearSummary({
    required this.year,
    required this.production,
    required this.sales,
    required this.revenueSales,
    required this.revenueOther,
    required this.revenueTotal,
    required this.expProduction,
    required this.expHarvesting,
    required this.expTotal,
    required this.byCategory,
    required this.byLogType,
    required this.outstanding,
    required this.profit,
    required this.logs,
    required this.harvests,
    required this.salesCount,
  });

  factory YearSummary.fromJson(Map<String, dynamic> j) {
    List<Map<String, dynamic>> rows(dynamic v) =>
        ((v ?? []) as List).map((e) => e as Map<String, dynamic>).toList();
    final rev = (j['revenue'] ?? {}) as Map<String, dynamic>;
    final exp = (j['expenses'] ?? {}) as Map<String, dynamic>;
    final cnt = (j['counts'] ?? {}) as Map<String, dynamic>;

    return YearSummary(
      year: _i(j['year']),
      production: rows(j['production'])
          .map((r) => ProductionRow(r['unit'] as String, _d(r['total_harvested']), _d(r['standard']),
              _d(r['rejected']), _d(r['loss']), r['commercial_share'] == null ? null : _d(r['commercial_share'])))
          .toList(),
      sales: rows(j['sales'])
          .map((r) => SalesRow(r['unit'] as String, _d(r['quantity_sold']), _d(r['sales_amount']),
              _d(r['amount_paid']), _d(r['outstanding'])))
          .toList(),
      revenueSales: _d(rev['sales']),
      revenueOther: _d(rev['other_income']),
      revenueTotal: _d(rev['total']),
      expProduction: _d(exp['production']),
      expHarvesting: _d(exp['harvesting']),
      expTotal: _d(exp['total']),
      byCategory: rows(exp['by_category']).map((r) => CostSlice(r['category'] as String, null, _d(r['amount']))).toList(),
      byLogType: rows(exp['by_log_type'])
          .map((r) => CostSlice(r['name'] as String, r['cost_group'] as String?, _d(r['amount'])))
          .toList(),
      outstanding: _d(j['outstanding_payments']),
      profit: _d(j['estimated_profit']),
      logs: _i(cnt['logs']),
      harvests: _i(cnt['harvests']),
      salesCount: _i(cnt['sales']),
    );
  }

  bool get isEmpty => logs == 0 && salesCount == 0 && revenueTotal == 0 && expTotal == 0;
}
