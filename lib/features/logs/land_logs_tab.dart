import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../lands/land_model.dart';
import 'log_form_screen.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// Tab "Nhật ký": nhật ký của MỘT vườn trong MỘT năm, có lọc theo loại.
class LandLogsTab extends StatefulWidget {
  final Land land;
  final int year;
  final VoidCallback onChanged;
  const LandLogsTab({super.key, required this.land, required this.year, required this.onChanged});

  @override
  State<LandLogsTab> createState() => _LandLogsTabState();
}

class _LandLogsTabState extends State<LandLogsTab> {
  final _repo = LogRepository();

  List<LogType> _types = [];
  List<ActivityLog> _logs = [];
  String? _filter; // mã loại nhật ký, null = tất cả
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
      _logs = await _repo.list(widget.land.id, year: widget.year, typeCode: _filter);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openForm(LogType type, {ActivityLog? log}) async {
    final savedYear = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => LogFormScreen(landId: widget.land.id, type: type, log: log, initialYear: widget.year),
      ),
    );
    if (savedYear == null) return;
    widget.onChanged();
    _load();
    if (savedYear != widget.year && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Nhật ký được lưu vào năm $savedYear. Chọn năm $savedYear để xem.')),
      );
    }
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
                subtitle: t.description == null ? null : Text(t.description!, maxLines: 1, overflow: TextOverflow.ellipsis),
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
    final parts = <String>[];

    if (log.scopeType != 'whole_land') {
      final scope = StringBuffer(scopeTypeLabels[log.scopeType] ?? log.scopeType);
      if (log.scopeValue != null) scope.write(' ${Format.qty(log.scopeValue!)}${log.scopeUnit == null ? '' : ' ${log.scopeUnit}'}');
      if (log.scopeNote != null) scope.write(' (${log.scopeNote})');
      parts.add(scope.toString());
    }
    if (log.isHarvest && log.harvestLines.isNotEmpty) {
      final byUnit = <String, double>{};
      for (final h in log.harvestLines) {
        byUnit[h.unit] = (byUnit[h.unit] ?? 0) + h.quantity.toDouble();
      }
      parts.add('Thu hoạch: ${byUnit.entries.map((e) => '${Format.qty(e.value)} ${e.key}').join(', ')}');
    }
    if (type != null) {
      var shown = 0;
      for (final f in type.fields) {
        final v = log.data[f.key];
        if (v == null || v.toString().isEmpty || v == false) continue;
        final text = v is bool ? 'Có' : (v is List ? v.join(', ') : v.toString());
        parts.add('${f.label}: $text${f.unit != null ? ' ${f.unit}' : ''}');
        if (++shown == 2) break;
      }
    }
    if (log.workerCount != null) parts.add('${log.workerCount} người');
    if (log.totalCost > 0) parts.add('Chi phí: ${Format.money(log.totalCost)}');
    return parts.join('  ·  ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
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
      return Center(child: Text('Năm ${widget.year} chưa có nhật ký.\nBấm "Thêm nhật ký" để ghi lại một hoạt động.', textAlign: TextAlign.center));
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
            title: Text('${log.typeName}  ·  ${log.logDate}${log.timeShort == null ? '' : ' ${log.timeShort}'}'),
            subtitle: Text(_summary(log), maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (log.attachments.isNotEmpty) ...[const Icon(Icons.photo, size: 18), Text('${log.attachments.length}')],
              if (log.inputSource == 'voice') const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.mic, size: 18)),
            ]),
            onTap: type == null ? null : () => _openForm(type, log: log),
          );
        },
      ),
    );
  }
}
