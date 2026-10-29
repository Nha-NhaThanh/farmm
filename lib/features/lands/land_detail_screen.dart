import 'package:flutter/material.dart';

import '../../core/api_client.dart';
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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete land?'),
        content: Text(
          '"${land.name}" and all of its activity logs '
              'will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    try {
      await _repo.delete(land.id);

      if (!mounted) return;

      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;

      // If the server confirms this land no longer exists,
      // return to the list so it can reload from the server.
      if (e.statusCode == 404) {
        Navigator.pop(context, true);
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e, st) {
      debugPrint('Delete land failed: $e\n$st');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete land: $e')),
      );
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
              title: Text(land?.name ?? 'Land'),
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
                _row('Crop', land!.cropType),
                _row('Area', land.areaLabel),
                _row('Soil', land.soilType),
                _row('Location', land.locationNote),
                _row('Status', land.status),
                _row('Notes', land.notes),
                const SizedBox(height: 24),
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.event_note),
                    title: Text('Activity logs'),
                    subtitle: Text('Planting, weeding, harvest... coming in the next step.'),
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
