import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'finance_models.dart';
import 'finance_repository.dart';
import 'income_form_screen.dart';
import 'sale_form_screen.dart';

/// Tab "Bán hàng": giao dịch bán và thu nhập khác của MỘT vườn trong MỘT năm.
class SalesTab extends StatefulWidget {
  final int landId;
  final int year;
  final VoidCallback onChanged;
  const SalesTab({super.key, required this.landId, required this.year, required this.onChanged});

  @override
  State<SalesTab> createState() => _SalesTabState();
}

class _SalesTabState extends State<SalesTab> {
  final _repo = FinanceRepository();
  List<Sale> _sales = [];
  SalesTotals _totals = const SalesTotals(0, 0, 0, 0);
  List<OtherIncome> _incomes = [];
  double _incomeTotal = 0;
  bool _loading = true;
  String? _error;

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
      final (sales, totals) = await _repo.sales(widget.landId, widget.year);
      final (incomes, incomeTotal) = await _repo.incomes(widget.landId, widget.year);
      _sales = sales;
      _totals = totals;
      _incomes = incomes;
      _incomeTotal = incomeTotal;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _open(Widget screen) async {
    final savedYear = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => screen));
    if (savedYear == null) return;
    widget.onChanged();
    _load();
    if (savedYear != widget.year && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bản ghi được lưu vào năm $savedYear. Chọn năm $savedYear để xem.')),
      );
    }
  }

  Future<void> _add() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.shopping_basket),
            title: const Text('Thêm giao dịch bán'),
            onTap: () => Navigator.pop(context, 'sale'),
          ),
          ListTile(
            leading: const Icon(Icons.savings),
            title: const Text('Thêm thu nhập khác'),
            onTap: () => Navigator.pop(context, 'income'),
          ),
        ]),
      ),
    );
    if (choice == 'sale') {
      _open(SaleFormScreen(landId: widget.landId, initialYear: widget.year));
    } else if (choice == 'income') {
      _open(IncomeFormScreen(landId: widget.landId, initialYear: widget.year));
    }
  }

  Widget _statusChip(String status) {
    final (label, color) = switch (status) {
      'paid' => ('Đã thanh toán', Colors.green.shade700),
      'partial' => ('Thanh toán một phần', Colors.orange.shade800),
      _ => ('Chưa thanh toán', Theme.of(context).colorScheme.error),
    };
    return Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Thêm'),
      ),
      body: _body(),
    );
  }

  Widget _body() {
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
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 96), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Năm ${widget.year}', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              _line('Tổng giá trị bán', Format.withCurrency(_totals.salesAmount)),
              _line('Đã thu', Format.withCurrency(_totals.amountPaid)),
              _line('Còn phải thu', Format.withCurrency(_totals.outstanding), bold: true),
              _line('Thu nhập khác', Format.withCurrency(_incomeTotal)),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
          child: Text('Giao dịch bán (${_totals.count})', style: theme.textTheme.titleSmall),
        ),
        if (_sales.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Chưa có giao dịch bán trong năm này.')),
        for (final s in _sales)
          Card(
            child: ListTile(
              title: Text('${Format.money(s.totalAmount)} ${Format.currency}  ·  ${s.buyerName ?? 'Chưa rõ người mua'}'),
              subtitle: Text(
                '${s.saleDate} · ${Format.qty(s.quantity)} ${s.unit} × ${Format.money(s.unitPrice)}'
                '${s.gradeName == null ? '' : ' · ${s.gradeName}'}'
                '${s.outstanding > 0 ? '\nCòn phải thu: ${Format.money(s.outstanding)}' : ''}',
              ),
              isThreeLine: s.outstanding > 0,
              trailing: _statusChip(s.paymentStatus),
              onTap: () => _open(SaleFormScreen(landId: widget.landId, sale: s, initialYear: widget.year)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
          child: Text('Thu nhập khác (${_incomes.length})', style: theme.textTheme.titleSmall),
        ),
        if (_incomes.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Chưa có thu nhập khác trong năm này.')),
        for (final i in _incomes)
          Card(
            child: ListTile(
              title: Text('${Format.money(i.amount)} ${Format.currency}'),
              subtitle: Text('${i.incomeDate}${i.description == null ? '' : ' · ${i.description}'}'),
              onTap: () => _open(IncomeFormScreen(landId: widget.landId, income: i, initialYear: widget.year)),
            ),
          ),
      ]),
    );
  }

  Widget _line(String label, String value, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ]),
      );
}
