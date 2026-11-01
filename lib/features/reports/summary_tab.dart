import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../logs/log_models.dart';
import 'report_models.dart';
import 'report_repository.dart';

/// Tab "Tổng kết": báo cáo của MỘT vườn trong MỘT năm.
class SummaryTab extends StatefulWidget {
  final int landId;
  final int year;
  const SummaryTab({super.key, required this.landId, required this.year});

  @override
  State<SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<SummaryTab> {
  final _repo = ReportRepository();
  YearSummary? _s;
  String? _error;
  bool _loading = true;

  static final Map<String, String> _costLabels = {'material': 'Vật tư', ...costCategoryLabels};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _s = await _repo.summary(widget.landId, widget.year);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Widget _stat(String label, double value, {Color? color}) => Expanded(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(Format.money(value), style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color, fontWeight: FontWeight.bold)),
              Text(Format.currency, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            ...children,
          ]),
        ),
      );

  Widget _line(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ]),
      );

  Widget _bars(List<CostSlice> items, double total, String Function(CostSlice) label) => Column(children: [
        for (final c in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(label(c))),
                Text(Format.money(c.amount)),
              ]),
              const SizedBox(height: 2),
              LinearProgressIndicator(value: total > 0 ? (c.amount / total).clamp(0.0, 1.0) : 0, minHeight: 5),
            ]),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Thử lại')),
        ]),
      );
    }
    final s = _s!;
    if (s.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Năm ${s.year} chưa có dữ liệu.\nHãy thêm nhật ký hoặc giao dịch bán trong năm này.', textAlign: TextAlign.center),
        ),
      );
    }

    final profitColor = s.profit >= 0 ? Colors.green.shade700 : Theme.of(context).colorScheme.error;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        Text('Tổng kết năm ${s.year}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Row(children: [_stat('Tổng doanh thu', s.revenueTotal), _stat('Tổng chi phí', s.expTotal)]),
        Row(children: [
          _stat('Lợi nhuận ước tính', s.profit, color: profitColor),
          _stat('Còn phải thu', s.outstanding, color: s.outstanding > 0 ? Colors.orange.shade800 : null),
        ]),
        _section('Sản lượng', [
          if (s.production.isEmpty) const Text('Chưa có thu hoạch trong năm.'),
          for (final p in s.production) ...[
            _line('Tổng thu hoạch', '${Format.qty(p.total)} ${p.unit}', bold: true),
            _line('   Đạt chuẩn', '${Format.qty(p.standard)} ${p.unit}'),
            _line('   Loại bỏ', '${Format.qty(p.rejected)} ${p.unit}'),
            _line('   Hao hụt', '${Format.qty(p.loss)} ${p.unit}'),
            if (p.commercialShare != null) _line('   Tỷ lệ đạt chuẩn', '${(p.commercialShare! * 100).toStringAsFixed(1)}%'),
            const Divider(),
          ],
        ]),
        _section('Doanh thu', [
          _line('Bán nông sản', Format.money(s.revenueSales)),
          _line('Thu nhập khác', Format.money(s.revenueOther)),
          _line('Tổng doanh thu', Format.money(s.revenueTotal), bold: true),
          if (s.sales.isNotEmpty) const Divider(),
          for (final r in s.sales) ...[
            _line('Đã bán (${r.unit})', '${Format.qty(r.quantitySold)} ${r.unit}'),
            _line('   Giá trị bán', Format.money(r.salesAmount)),
            _line('   Đã thu', Format.money(r.amountPaid)),
            _line('   Còn phải thu', Format.money(r.outstanding)),
          ],
        ]),
        _section('Chi phí', [
          _line('Chi phí sản xuất', Format.money(s.expProduction)),
          _line('Chi phí thu hoạch', Format.money(s.expHarvesting)),
          _line('Tổng chi phí', Format.money(s.expTotal), bold: true),
          if (s.byCategory.isNotEmpty) ...[
            const Divider(),
            Text('Theo loại chi phí', style: Theme.of(context).textTheme.bodySmall),
            _bars(s.byCategory, s.expTotal, (c) => _costLabels[c.label] ?? c.label),
          ],
          if (s.byLogType.isNotEmpty) ...[
            const Divider(),
            Text('Theo loại nhật ký', style: Theme.of(context).textTheme.bodySmall),
            _bars(s.byLogType, s.expTotal, (c) => c.group == 'harvest' ? '${c.label} (thu hoạch)' : c.label),
          ],
        ]),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            '${s.logs} nhật ký · ${s.harvests} đợt thu hoạch · ${s.salesCount} giao dịch bán\n'
            'Lợi nhuận ước tính = tổng doanh thu − tổng chi phí. Khoản còn phải thu vẫn được tính vào doanh thu. '
            'Mỗi bản ghi thuộc về năm của ngày ghi trên bản ghi đó.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ]),
    );
  }
}
