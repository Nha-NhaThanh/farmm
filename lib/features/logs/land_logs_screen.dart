import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../lands/land_model.dart';
import 'log_form_screen.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// All activity logs of one land, filterable by type.
class LandLogsScreen extends StatefulWidget {
  final Land land;
  const LandLogsScreen({super.key, required this.land});

  @override
  State<LandLogsScreen> createState() => _LandLogsScreenState();
}

class _LandLogsScreenState extends State<LandLogsScreen> {
  final _repo = LogRepository();

  List<LogType> _types = [];
  List<ActivityLog> _logs = [];
  String? _filter; // log type code, null = all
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
      _types = await _repo.types();
      _logs = await _repo.list(widget.land.id, typeCode: _filter);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openForm(LogType type, {ActivityLog? log}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LogFormScreen(landId: widget.land.id, type: type, log: log),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _chooseTypeAndAdd() async {
    final type = await showModalBottomSheet<LogType>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Thêm nhật ký', style: TextStyle(fontWeight: FontWeight.bold))),
            for (final t in _types)
              ListTile(
                leading: Icon(t.iconData),
                title: Text(t.name),
                onTap: () => Navigator.pop(context, t),
              ),
          ],
        ),
      ),
    );
    if (type != null) _openForm(type);
  }

  String _summary(ActivityLog log) {
    final type = _types.where((t) => t.code == log.typeCode).firstOrNull;
    if (type == null) return '';
    final parts = <String>[];
    for (final f in type.fields) {
      final v = log.data[f.key];
      if (v == null || v.toString().isEmpty) continue;
      final shown = v is bool ? (v ? 'Có' : 'Không') : v.toString();
      parts.add('${f.label}: $shown${f.unit != null ? ' ${f.unit}' : ''}');
      if (parts.length == 3) break;
    }
    return parts.join('  ·  ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Nhật ký: ${widget.land.name}')),
      floatingActionButton: _types.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _chooseTypeAndAdd,
              icon: const Icon(Icons.add),
              label: const Text('Thêm nhật ký'),
            ),
      body: Column(children: [
        if (_types.isNotEmpty)
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tất cả'),
                    selected: _filter == null,
                    onSelected: (_) {
                      _filter = null;
                      _load();
                    },
                  ),
                ),
                for (final t in _types)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(t.iconData, size: 18),
                      label: Text(t.name),
                      selected: _filter == t.code,
                      onSelected: (_) {
                        _filter = t.code;
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
        Expanded(child: _body()),
      ]),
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
    if (_logs.isEmpty) {
      return const Center(child: Text('Chưa có nhật ký nào.\nNhấn "Thêm nhật ký" để tạo thêm hoạt động.', textAlign: TextAlign.center));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: _logs.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final log = _logs[i];
          final type = _types.where((t) => t.code == log.typeCode).firstOrNull;
          return ListTile(
            leading: CircleAvatar(child: Icon(type?.iconData ?? Icons.event_note)),
            title: Text('${log.typeName}  ·  ${log.logDate}'),
            subtitle: Text(_summary(log), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: log.inputSource == 'voice' ? const Icon(Icons.mic, size: 18) : null,
            onTap: type == null ? null : () => _openForm(type, log: log),
          );
        },
      ),
    );
  }
}
