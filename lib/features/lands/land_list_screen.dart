import 'package:flutter/material.dart';

import 'land_detail_screen.dart';
import 'land_form_screen.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Danh sách vườn của người dùng đang đăng nhập.
class LandListScreen extends StatefulWidget {
  const LandListScreen({super.key});

  @override
  State<LandListScreen> createState() => _LandListScreenState();
}

class _LandListScreenState extends State<LandListScreen> {
  final _repo = LandRepository();
  late Future<List<Land>> _future = _repo.list();

  /// Tải lại danh sách từ máy chủ.
  /// setState là bắt buộc: gán _future mà không gọi setState thì màn hình không vẽ lại.
  Future<void> _reload() async {
    final future = _repo.list();

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (e) {
      debugPrint('Lỗi tải danh sách vườn: $e');
    }
  }

  Future<void> _openForm() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const LandFormScreen(),
      ),
    );

    if (!mounted) return;

    if (saved == true) {
      await _reload();
    }
  }

  Future<void> _openDetail(Land land) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LandDetailScreen(
          landId: land.id,
        ),
      ),
    );

    if (!mounted) return;

    if (changed == true) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vườn của tôi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Thêm mảnh đất'),
      ),
      body: FutureBuilder<List<Land>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          // Mọi trạng thái đều nằm trong một ListView cuộn được,
          // nên kéo xuống để làm mới luôn hoạt động (kể cả khi danh sách trống hoặc ngắn).
          final List<Widget> children;
          if (snap.hasError) {
            debugPrint('Tải danh sách vườn thất bại: ${snap.error}');
            children = [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  Text('${snap.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _reload, child: const Text('Thử lại')),
                ]),
              ),
            ];
          } else if (snap.data!.isEmpty) {
            children = const [
              Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Chưa có vườn nào.\nBấm "Thêm vườn" để tạo vườn đầu tiên.\n(Kéo xuống để tải lại)',
                  textAlign: TextAlign.center,
                ),
              ),
            ];
          } else {
            children = [
              for (final l in snap.data!) ...[
                ListTile(
                  leading: CircleAvatar(child: Icon(l.isPerennial ? Icons.park : Icons.landscape)),
                  title: Text(l.name),
                  subtitle: Text([
                    if (l.cropType != null && l.cropType!.isNotEmpty) l.cropType!,
                    l.areaLabel,
                  ].join('  ·  ')),
                  trailing: l.status == 'active' ? null : Chip(label: Text(l.status)),
                  onTap: () => _openDetail(l),
                ),
                const Divider(height: 1),
              ],
            ];
          }

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 88),
              children: children,
            ),
          );
        },
      ),
    );
  }
}