import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../finance/sales_tab.dart';
import '../logs/land_logs_tab.dart';
import '../reports/report_repository.dart';
import '../reports/summary_tab.dart';
import 'land_form_screen.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Một vườn: chọn NĂM ở trên cùng, rồi xem Tổng kết / Nhật ký / Bán hàng của năm đó.
/// Dữ liệu các năm tách biệt hoàn toàn; xem năm cũ không ảnh hưởng năm hiện tại.
class LandDetailScreen extends StatefulWidget {
  final int landId;
  const LandDetailScreen({super.key, required this.landId});

  @override
  State<LandDetailScreen> createState() => _LandDetailScreenState();
}

class _LandDetailScreenState extends State<LandDetailScreen> {
  final _lands = LandRepository();
  final _reports = ReportRepository();
  late Future<Land> _future = _lands.get(widget.landId);

  int _year = DateTime.now().year;
  List<int> _dataYears = [];
  bool _changed = false; // báo cho danh sách vườn tải lại

  @override
  void initState() {
    super.initState();
    _loadYears();
  }

  Future<void> _loadYears() async {
    try {
      final years = await _reports.years(widget.landId);
      if (mounted) setState(() => _dataYears = years);
    } on ApiException {
      // giữ danh sách năm hiện có
    }
  }

  /// Các năm có dữ liệu + năm nay + năm sau + năm đang chọn (mới nhất trước).
  List<int> get _yearOptions {
    final now = DateTime.now().year;
    final set = {..._dataYears, now, now + 1, _year};
    return set.toList()..sort((a, b) => b.compareTo(a));
  }

  Future<void> _edit(Land land) async {
    final saved = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => LandFormScreen(land: land)));
    if (!mounted) return;
    if (saved == true) {
      _changed = true;
      setState(() => _future = _lands.get(widget.landId));
    }
  }

  Future<void> _delete(Land land) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa vườn?'),
        content: Text('Vườn "${land.name}" cùng toàn bộ nhật ký, doanh thu và hình ảnh của tất cả các năm sẽ bị xóa vĩnh viễn.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _lands.delete(land.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _yearBar() {
    final opts = _yearOptions;
    final idx = opts.indexOf(_year);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(children: [
        const Icon(Icons.calendar_month),
        const SizedBox(width: 8),
        const Text('Năm', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Năm trước',
          onPressed: idx < opts.length - 1 ? () => setState(() => _year = opts[idx + 1]) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        DropdownButton<int>(
          value: _year,
          items: opts.map((y) => DropdownMenuItem(value: y, child: Text('$y'))).toList(),
          onChanged: (v) => setState(() => _year = v!),
        ),
        IconButton(
          tooltip: 'Năm sau',
          onPressed: idx > 0 ? () => setState(() => _year = opts[idx - 1]) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: FutureBuilder<Land>(
        future: _future,
        builder: (context, snap) {
          final land = snap.data;
          return DefaultTabController(
            length: 4,
            child: Scaffold(
              appBar: AppBar(
                title: Text(land?.name ?? 'Vườn'),
                actions: land == null
                    ? null
                    : [
                        IconButton(icon: const Icon(Icons.edit), tooltip: 'Sửa vườn', onPressed: () => _edit(land)),
                        IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xóa vườn', onPressed: () => _delete(land)),
                      ],
                bottom: land == null
                    ? null
                    : const TabBar(tabs: [
                        Tab(text: 'Tổng kết'),
                        Tab(text: 'Nhật ký'),
                        Tab(text: 'Bán hàng'),
                        Tab(text: 'Thông tin'),
                      ]),
              ),
              body: () {
                if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
                if (snap.hasError || land == null) return Center(child: Text('${snap.error}'));
                return Column(children: [
                  _yearBar(),
                  const Divider(height: 1),
                  Expanded(
                    child: TabBarView(children: [
                      SummaryTab(key: ValueKey('summary-$_year'), landId: land.id, year: _year),
                      LandLogsTab(key: ValueKey('logs-$_year'), land: land, year: _year, onChanged: _loadYears),
                      SalesTab(key: ValueKey('sales-$_year'), landId: land.id, year: _year, onChanged: _loadYears),
                      _InfoTab(land: land),
                    ]),
                  ),
                ]);
              }(),
            ),
          );
        },
      ),
    );
  }
}

class _InfoTab extends StatelessWidget {
  final Land land;
  const _InfoTab({required this.land});

  Widget _row(String label, String? value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey))),
          Expanded(child: Text(value == null || value.isEmpty ? '-' : value)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    const statuses = {'active': 'Đang canh tác', 'fallow': 'Nghỉ đất', 'archived': 'Lưu trữ'};
    return ListView(padding: const EdgeInsets.all(16), children: [
      _row('Nhóm cây', land.categoryLabel),
      _row('Cây trồng', land.cropType),
      _row('Diện tích', land.areaLabel),
      if (land.isPerennial) _row('Số cây', land.treeCount?.toString()),
      _row('Loại đất', land.soilType),
      _row('Vị trí', land.locationNote),
      _row('Trạng thái', statuses[land.status] ?? land.status),
      _row('Ghi chú', land.notes),
    ]);
  }
}
