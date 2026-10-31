import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../logs/land_logs_screen.dart';
import 'land_form_screen.dart';
import 'land_model.dart';
import 'land_repository.dart';

class LandDetailScreen extends StatefulWidget {
  final int landId;
  const LandDetailScreen({super.key, required this.landId});

  @override
  State<LandDetailScreen> createState() => _LandDetailScreenState();
}

class _LandDetailScreenState extends State<LandDetailScreen> {
  final _repo = LandRepository();
  late Future<Land> _future = _repo.get(widget.landId);
  bool _changed = false; // tells the list screen to refresh

  String _statusLabel(String status) {
    switch (status) {
      case 'active':
        return 'Đang hoạt động';
      case 'fallow':
        return 'Để đất nghỉ';
      case 'archived':
        return 'Đã lưu trữ';
      default:
        return status;
    }
  }


  Future<void> _edit(Land land) async {
    final saved = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => LandFormScreen(land: land)));
    if (saved == true) {
      _changed = true;
      setState(() => _future = _repo.get(widget.landId));
    }
  }

  Future<void> _delete(Land land) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa mảnh đất này?'),
        content: Text('"${land.name}" và tất cả dữ liệu sẽ xóa vĩnh viễn.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.delete(land.id);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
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
          return Scaffold(
            appBar: AppBar(
              title: Text(land?.name ?? 'Mảnh đất'),
              actions: land == null
                  ? null
                  : [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(land)),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(land)),
              ],
            ),
            body: () {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              return ListView(padding: const EdgeInsets.all(16), children: [
                _row('Mảnh đất', land!.cropType),
                _row('Diện tích', land.areaLabel),
                _row('Loại đất', land.soilType),
                _row('Địa chỉ', land.locationNote),
                _row('Tình trạng', _statusLabel(land.status)),
                _row('Ghi chú', land.notes),
                const SizedBox(height: 24),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_note),
                    title: const Text('Nhật ký canh tác'),
                    subtitle: const Text('Gieo trồng, thu hoạch,...'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => LandLogsScreen(land: land)),
                    ),
                  ),
                ),
              ]);
            }(),
          );
        },
      ),
    );
  }

  Widget _row(String label, String? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 90, child: Text(label, style: const TextStyle(color: Colors.grey))),
      Expanded(child: Text(value == null || value.isEmpty ? '-' : value)),
    ]),
  );
}
