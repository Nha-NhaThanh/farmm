import 'package:flutter/material.dart';

import 'crop_model.dart';
import 'crop_repository.dart';
import 'land_detail_screen.dart';
import 'land_form_screen.dart';
import 'land_model.dart';
import 'land_repository.dart';

/// Danh sách vườn, có bộ lọc theo nhóm cây và loại cây trồng.
class LandListScreen extends StatefulWidget {
  const LandListScreen({super.key});

  @override
  State<LandListScreen> createState() => _LandListScreenState();
}

class _LandListScreenState extends State<LandListScreen> {
  static const _statusLabels = {'active': 'Đang canh tác', 'fallow': 'Nghỉ đất', 'archived': 'Lưu trữ'};

  final _repo = LandRepository();
  final _cropRepo = CropRepository();

  String? _category; // null = all categories
  int? _cropId; // null = all crops
  List<Crop> _crops = [];
  late Future<List<Land>> _future = _repo.list();

  @override
  void initState() {
    super.initState();
    _loadCrops();
  }

  Future<void> _loadCrops() async {
    try {
      final crops = await _cropRepo.list();
      if (mounted) setState(() => _crops = crops);
    } catch (_) {
      // the filter just stays hidden if the list cannot be loaded
    }
  }

  void _reload() {
    setState(() {
      _future = _repo.list(
        cropId: _cropId,
        category: _category,
      );
    });
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

    if (!mounted) return;

    if (changed == true) {
      await _loadCrops();
      _reload();
    }
  }

  Widget _filters() {
    final cropsOfCategory = _crops.where((c) => c.category == _category).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, children: [
          ChoiceChip(
            label: const Text('Tất cả'),
            selected: _category == null,
            onSelected: (_) {
              _category = null;
              _cropId = null;
              _reload();
            },
          ),
          for (final e in const {'short_cycle': 'Cây ngắn ngày', 'perennial_tree': 'Cây lâu năm'}.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: _category == e.key,
              onSelected: (_) {
                _category = e.key;
                _cropId = null;
                _reload();
              },
            ),
        ]),
        if (_category != null && cropsOfCategory.isNotEmpty)
          DropdownButton<int?>(
            value: cropsOfCategory.any((c) => c.id == _cropId) ? _cropId : null,
            isExpanded: true,
            hint: const Text('Tất cả loại cây'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('Tất cả loại cây')),
              for (final c in cropsOfCategory) DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
            ],
            onChanged: (v) {
              _cropId = v;
              _reload();
            },
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _category != null || _cropId != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Vườn của tôi')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const LandFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('Thêm mảnh đất'),
      ),
      body: Column(children: [
        _filters(),
        Expanded(
          child: FutureBuilder<List<Land>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${snap.error}', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _reload, child: const Text('Thử lại')),
                    ]),
                  ),
                );
              }
              final lands = snap.data!;
              if (lands.isEmpty) {
                return Center(
                  child: Text(
                    filtered ? 'Không có vườn nào phù hợp với bộ lọc.' : 'Chưa có vườn nào.\nBấm "Thêm vườn" để tạo vườn đầu tiên.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  final future = _repo.list(
                    cropId: _cropId,
                    category: _category,
                  );

                  setState(() {
                    _future = future;
                  });

                  await future;
                },
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: lands.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final l = lands[i];
                    return ListTile(
                      leading: CircleAvatar(child: Icon(l.isPerennial ? Icons.park : Icons.grass)),
                      title: Text(l.name),
                      subtitle: Text([
                        if (l.cropType != null && l.cropType!.isNotEmpty) l.cropType!,
                        l.areaLabel,
                      ].join('  ·  ')),
                      trailing: l.status == 'active' ? null : Chip(label: Text(_statusLabels[l.status] ?? l.status)),
                      onTap: () => _open(LandDetailScreen(landId: l.id)),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
