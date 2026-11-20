import 'package:flutter/material.dart';

import '../../core/format.dart';
import 'log_models.dart';

String? _optNumber(String? v) =>
    (v == null || v.trim().isEmpty) ? null : (Format.parse(v) == null ? 'Nhập một số' : null);

String? _cleanOrNull(String s) => s.trim().isEmpty ? null : s.trim();

/// Card with a title, the rows, an optional error line and an "add" button.
class _EditorCard extends StatelessWidget {
  final String title;
  final String? hint;
  final String addLabel;
  final VoidCallback onAdd;
  final List<Widget> rows;
  final String? error;

  const _EditorCard({
    required this.title,
    this.hint,
    required this.addLabel,
    required this.onAdd,
    required this.rows,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (hint != null)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(hint!, style: theme.textTheme.bodySmall)),
            const SizedBox(height: 8),
            ...rows,
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(error!, style: TextStyle(color: theme.colorScheme.error)),
              ),
            OutlinedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: Text(addLabel)),
          ],
        ),
      ),
    );
  }
}

class _RowBox extends StatelessWidget {
  final Widget child;
  const _RowBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      );
}

// ---------------------------------------------------------------------
// Materials
// ---------------------------------------------------------------------

class _MatRow {
  final Key key = UniqueKey();
  final name = TextEditingController();
  final details = TextEditingController();
  final qty = TextEditingController();
  final unit = TextEditingController();
  final cost = TextEditingController();

  _MatRow([MaterialItem? m]) {
    if (m != null) {
      name.text = m.name;
      details.text = m.details ?? '';
      qty.text = m.quantity == null ? '' : Format.qty(m.quantity!);
      unit.text = m.unit ?? '';
      cost.text = m.cost == null ? '' : Format.qty(m.cost!);
    }
  }

  bool get blank => [name, details, qty, unit, cost].every((c) => c.text.trim().isEmpty);

  void dispose() {
    for (final c in [name, details, qty, unit, cost]) {
      c.dispose();
    }
  }
}

class MaterialsEditor extends StatefulWidget {
  final List<MaterialItem> initial;
  final bool required;
  const MaterialsEditor({super.key, this.initial = const [], this.required = false});

  @override
  State<MaterialsEditor> createState() => MaterialsEditorState();

}

class MaterialsEditorState extends State<MaterialsEditor> {
  final _formKey = GlobalKey<FormState>();
  final List<_MatRow> _rows = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _rows.addAll(widget.initial.map((m) => _MatRow(m)));
    if (_rows.isEmpty && widget.required) _rows.add(_MatRow());
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }
  void setFromVoice(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return;

    setState(() {
      for (final item in items) {
        final row = _MatRow();

        row.name.text = (item['name'] ?? item['material_name'] ?? '').toString();
        row.details.text =
            (item['details'] ?? item['description'] ?? '').toString();

        final quantity = item['quantity'] ?? item['qty'];
        if (quantity != null) {
          row.qty.text = quantity.toString();
        }

        row.unit.text = (item['unit'] ?? '').toString();

        final cost = item['cost'] ?? item['amount'];
        if (cost != null) {
          row.cost.text = cost.toString();
        }

        _rows.add(row);
      }

      _error = null;
    });
  }

  bool validate() {
    final formOk = _formKey.currentState?.validate() ?? false;
    final active = _rows.where((r) => !r.blank).length;
    final err = (widget.required && active == 0) ? 'Loại nhật ký này cần ít nhất một vật tư' : null;
    setState(() => _error = err);
    return formOk && err == null;
  }

  List<Map<String, dynamic>> collect() => _rows
      .where((r) => !r.blank)
      .map((r) => <String, dynamic>{
            'name': r.name.text.trim(),
            'details': _cleanOrNull(r.details.text),
            'quantity': Format.parse(r.qty.text),
            'unit': _cleanOrNull(r.unit.text),
            'cost': Format.parse(r.cost.text),
          })
      .toList();

  void _remove(_MatRow row) {
    setState(() => _rows.remove(row));
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _EditorCard(
        title: widget.required ? 'Vật tư *' : 'Vật tư',
        hint: 'Phân bón, thuốc bảo vệ thực vật, hạt giống... (kèm thành phần / hoạt chất nếu có)',
        addLabel: 'Thêm vật tư',
        onAdd: () => setState(() => _rows.add(_MatRow())),
        error: _error,
        rows: [
          for (final r in _rows)
            _RowBox(
              key: r.key,
              child: Column(children: [
                TextFormField(
                  controller: r.name,
                  decoration: InputDecoration(
                    labelText: 'Tên vật tư *',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Xóa vật tư',
                      onPressed: () => _remove(r),
                    ),
                  ),
                  validator: (v) => ((v ?? '').trim().isEmpty && !r.blank) ? 'Nhập tên vật tư' : null,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: r.details,
                  decoration: const InputDecoration(labelText: 'Thành phần / hoạt chất / chi tiết'),
                ),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: r.qty,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Số lượng'),
                      validator: _optNumber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextFormField(controller: r.unit, decoration: const InputDecoration(labelText: 'Đơn vị tính')),
                  ),
                ]),
                const SizedBox(height: 8),
                TextFormField(
                  controller: r.cost,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Chi phí', suffixText: Format.currency),
                  validator: _optNumber,
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Other costs (labor, equipment rental, fuel, other)
// ---------------------------------------------------------------------

class _CostRow {
  final Key key = UniqueKey();
  String category;
  final desc = TextEditingController();
  final amount = TextEditingController();

  _CostRow([CostItem? c]) : category = c?.category ?? 'labor' {
    if (c != null) {
      desc.text = c.description ?? '';
      amount.text = Format.qty(c.amount);
    }
  }

  bool get blank => desc.text.trim().isEmpty && amount.text.trim().isEmpty;

  void dispose() {
    desc.dispose();
    amount.dispose();
  }
}

class CostsEditor extends StatefulWidget {
  final List<CostItem> initial;
  const CostsEditor({super.key, this.initial = const []});

  @override
  State<CostsEditor> createState() => CostsEditorState();
}

class CostsEditorState extends State<CostsEditor> {
  final _formKey = GlobalKey<FormState>();
  final List<_CostRow> _rows = [];

  @override
  void initState() {
    super.initState();
    _rows.addAll(widget.initial.map((c) => _CostRow(c)));
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }
  void setFromVoice(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return;

    setState(() {
      for (final item in items) {
        final row = _CostRow();

        final category = (item['category'] ?? 'other').toString();

        row.category = costCategoryLabels.containsKey(category)
            ? category
            : 'other';

        row.desc.text = (
            item['description'] ??
                item['name'] ??
                item['desc'] ??
                ''
        ).toString();

        final amount = item['amount'] ?? item['cost'];
        if (amount != null) {
          row.amount.text = amount.toString();
        }

        _rows.add(row);
      }
    });
  }
  bool validate() => _formKey.currentState?.validate() ?? false;

  List<Map<String, dynamic>> collect() => _rows
      .where((r) => !r.blank)
      .map((r) => <String, dynamic>{
            'category': r.category,
            'description': _cleanOrNull(r.desc.text),
            'amount': Format.parse(r.amount.text),
          })
      .toList();

  void _remove(_CostRow row) {
    setState(() => _rows.remove(row));
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _EditorCard(
        title: 'Chi phí phát sinh',
        hint: 'Nhân công, thuê thiết bị, nhiên liệu... (chi phí vật tư nhập ở mục Vật tư)',
        addLabel: 'Thêm chi phí',
        onAdd: () => setState(() => _rows.add(_CostRow())),
        rows: [
          for (final r in _rows)
            _RowBox(
              key: r.key,
              child: Column(children: [
                DropdownButtonFormField<String>(
                  value: r.category,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Loại chi phí',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Xóa chi phí',
                      onPressed: () => _remove(r),
                    ),
                  ),
                  items: costCategoryLabels.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => r.category = v ?? r.category),
                ),
                const SizedBox(height: 8),
                TextFormField(controller: r.desc, decoration: const InputDecoration(labelText: 'Mô tả')),
                const SizedBox(height: 8),
                TextFormField(
                  controller: r.amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Số tiền *', suffixText: Format.currency),
                  validator: (v) {
                    if (r.blank) return null;
                    if ((v ?? '').trim().isEmpty) return 'Nhập số tiền';
                    final n = Format.parse(v);
                    return (n == null || n < 0) ? 'Số tiền không hợp lệ' : null;
                  },
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Harvest yield lines (by grade / size, with rejected and lost produce)
// ---------------------------------------------------------------------

class _HarvestRow {
  final Key key = UniqueKey();
  String kind;
  final grade = TextEditingController();
  final qty = TextEditingController();
  final unit = TextEditingController();

  _HarvestRow([HarvestLine? h, String defaultUnit = 'kg']) : kind = h?.kind ?? 'standard' {
    if (h != null) {
      grade.text = h.gradeName ?? '';
      qty.text = Format.qty(h.quantity);
      unit.text = h.unit;
    } else {
      unit.text = defaultUnit;
    }
  }

  bool get blank => grade.text.trim().isEmpty && qty.text.trim().isEmpty;

  void dispose() {
    grade.dispose();
    qty.dispose();
    unit.dispose();
  }
}

class HarvestLinesEditor extends StatefulWidget {
  final List<HarvestLine> initial;
  const HarvestLinesEditor({super.key, this.initial = const []});

  @override
  State<HarvestLinesEditor> createState() => HarvestLinesEditorState();
}

class HarvestLinesEditorState extends State<HarvestLinesEditor> {
  final _formKey = GlobalKey<FormState>();
  final List<_HarvestRow> _rows = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _rows.addAll(widget.initial.map((h) => _HarvestRow(h)));
    if (_rows.isEmpty) _rows.add(_HarvestRow());
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }
  void setFromVoice(List<Map<String, dynamic>> items) {
    if (items.isEmpty) return;

    setState(() {
      for (final item in items) {
        final row = _HarvestRow();

        row.grade.text = (
            item['grade_name'] ??
                item['grade'] ??
                item['name'] ??
                ''
        ).toString();

        final kind = (item['kind'] ?? 'standard').toString();

        row.kind = harvestKindLabels.containsKey(kind)
            ? kind
            : 'standard';

        final quantity = item['quantity'] ?? item['qty'];
        if (quantity != null) {
          row.qty.text = quantity.toString();
        }

        final unit = item['unit'];
        if (unit != null && unit.toString().trim().isNotEmpty) {
          row.unit.text = unit.toString();
        }

        _rows.add(row);
      }

      _error = null;
    });
  }
  bool validate() {
    final formOk = _formKey.currentState?.validate() ?? false;
    final err = _rows.every((r) => r.blank) ? 'Cần ít nhất một dòng sản lượng' : null;
    setState(() => _error = err);
    return formOk && err == null;
  }

  List<Map<String, dynamic>> collect() => _rows
      .where((r) => !r.blank)
      .map((r) => <String, dynamic>{
            'grade_name': _cleanOrNull(r.grade.text),
            'kind': r.kind,
            'quantity': Format.parse(r.qty.text),
            'unit': r.unit.text.trim(),
          })
      .toList();

  void _remove(_HarvestRow row) {
    setState(() => _rows.remove(row));
    WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _EditorCard(
        title: 'Sản lượng thu hoạch *',
        hint: 'Nhập theo từng phân loại (kích cỡ, hạng). Ghi riêng phần loại bỏ và hao hụt nếu có.',
        addLabel: 'Thêm dòng sản lượng',
        onAdd: () => setState(() => _rows.add(_HarvestRow(null, _rows.isEmpty ? 'kg' : _rows.last.unit.text))),
        error: _error,
        rows: [
          for (final r in _rows)
            _RowBox(
              key: r.key,
              child: Column(children: [
                TextFormField(
                  controller: r.grade,
                  decoration: InputDecoration(
                    labelText: 'Phân loại / hạng (nếu có)',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Xóa dòng',
                      onPressed: () => _remove(r),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: r.kind,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Loại'),
                  items: harvestKindLabels.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setState(() => r.kind = v ?? r.kind),
                ),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: r.qty,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Số lượng *'),
                      validator: (v) {
                        if (r.blank) return null;
                        final n = Format.parse(v);
                        return (n == null || n <= 0) ? 'Nhập số lớn hơn 0' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: r.unit,
                      decoration: const InputDecoration(labelText: 'Đơn vị *'),
                      validator: (v) => (!r.blank && (v ?? '').trim().isEmpty) ? 'Nhập đơn vị' : null,
                    ),
                  ),
                ]),
              ]),
            ),
        ],
      ),
    );
  }
}
