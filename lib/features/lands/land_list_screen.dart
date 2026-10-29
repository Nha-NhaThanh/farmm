import 'package:flutter/material.dart';

import 'land_detail_screen.dart';
import 'land_form_screen.dart';
import 'land_model.dart';
import 'land_repository.dart';

class LandListScreen extends StatefulWidget {
  const LandListScreen({super.key});

  @override
  State<LandListScreen> createState() => _LandListScreenState();
}

class _LandListScreenState extends State<LandListScreen> {
  final _repo = LandRepository();
  late Future<List<Land>> _future = _repo.list();

  Future<void> _reload() async {
    final future = _repo.list();

    if (!mounted) return;

    setState(() {
      _future = future;
    });

    try {
      await future;
    } catch (_) {
      // FutureBuilder sẽ hiển thị lỗi.
    }
  }



  Future<void> _open(Widget screen) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );

    if (!mounted) return;

    if (changed == true) {
      _reload();
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My lands')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const LandFormScreen()),
        icon: const Icon(Icons.add),
        label: const Text('Add land'),
      ),
      body: FutureBuilder<List<Land>>(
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
                  FilledButton(onPressed: _reload, child: const Text('Retry')),
                ]),
              ),
            );
          }
          final lands = snap.data!;
          if (lands.isEmpty) {
            return const Center(
                child: Text('No lands yet.\nTap "Add land" to create your first plot.',
                    textAlign: TextAlign.center));
          }
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: lands.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final l = lands[i];
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.landscape)),
                  title: Text(l.name),
                  subtitle: Text([
                    if (l.cropType != null && l.cropType!.isNotEmpty) l.cropType!,
                    l.areaLabel,
                  ].join('  ·  ')),
                  trailing: l.status == 'active' ? null : Chip(label: Text(l.status)),
                  onTap: () => _open(LandDetailScreen(landId: l.id)),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
