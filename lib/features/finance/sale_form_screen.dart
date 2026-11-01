import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'finance_models.dart';
import 'finance_repository.dart';

/// Thêm (sale == null) hoặc sửa giao dịch bán. Trả về NĂM của giao dịch khi đã lưu/xóa.
class SaleFormScreen extends StatefulWidget {
  final int landId;
  final Sale? sale;
  final int? initialYear;
  const SaleFormScreen({super.key, required this.landId, this.sale, this.initialYear});

  @override
  State<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends State<SaleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = FinanceRepository();

  late String _date = widget.sale?.saleDate ?? Format.defaultDateFor(widget.initialYear);
  late final _buyer = TextEditingController(text: widget.sale?.buyerName);
  late final _contact = TextEditingController(text: widget.sale?.buyerContact);
  late final _grade = TextEditingController(text: widget.sale?.gradeName);
  late final _qty = TextEditingController(text: widget.sale == null ? '' : Format.qty(widget.sale!.quantity));
  late final _unit = TextEditingController(text: widget.sale?.unit ?? 'kg');
  late final _price = TextEditingController(text: widget.sale == null ? '' : Format.qty(widget.sale!.unitPrice));
  late final _paid = TextEditingController(text: widget.sale == null ? '' : Format.qty(widget.sale!.amountPaid));
  late final _notes = TextEditingController(text: widget.sale?.notes);
  bool _saving = false;

  bool get _isEdit => widget.sale != null;

  @override
  void initState() {
    super.initState();
    for (final c in [_qty, _price, _paid]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_buyer, _contact, _grade, _qty, _unit, _price, _paid, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _total {
    final q = Format.parse(_qty.text);
    final p = Format.parse(_price.text);
    return (q == null || p == null) ? null : (q * p * 100).roundToDouble() / 100;
  }

  String get _statusText {
    final t = _total;
    final paid = Format.parse(_paid.text) ?? 0;
    if (t == null) return '-';
    if (paid >= t && t > 0) return 'Đã thanh toán đủ';
    if (paid > 0) return 'Thanh toán một phần (còn ${Format.money(t - paid)})';
    return 'Chưa thanh toán';
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_date) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      cancelText: 'Hủy',
      confirmText: 'Xác nhận',
    );
    if (picked != null) setState(() => _date = Format.date(picked));
  }

  String? _clean(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{
      'sale_date': _date,
      'buyer_name': _clean(_buyer),
      'buyer_contact': _clean(_contact),
      'grade_name': _clean(_grade),
      'quantity': Format.parse(_qty.text),
      'unit': _unit.text.trim(),
      'unit_price': Format.parse(_price.text),
      'amount_paid': Format.parse(_paid.text) ?? 0,
      'notes': _clean(_notes),
    };
    setState(() => _saving = true);
    try {
      final saved = _isEdit ? await _repo.updateSale(widget.sale!.id, body) : await _repo.createSale(widget.landId, body);
      if (mounted) Navigator.pop<int>(context, saved.saleYear);
    } on ApiException catch (e) {
      final details = e.fieldErrors.entries.take(3).map((x) => '${x.key}: ${x.value}').join('\n');
      _snack(details.isEmpty ? e.message : '${e.message}\n$details');
    } catch (e) {
      _snack('Lỗi: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa giao dịch bán này?'),
        content: const Text('Thao tác này không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.deleteSale(widget.sale!.id);
      if (mounted) Navigator.pop<int>(context, widget.sale!.saleYear);
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _total;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Sửa giao dịch bán' : 'Thêm giao dịch bán'),
        actions: [if (_isEdit) IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xóa', onPressed: _delete)],
      ),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày bán *', suffixIcon: Icon(Icons.calendar_today)),
              child: Text(_date),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _buyer, decoration: const InputDecoration(labelText: 'Người mua')),
          const SizedBox(height: 12),
          TextFormField(controller: _contact, decoration: const InputDecoration(labelText: 'Liên hệ người mua')),
          const SizedBox(height: 12),
          TextFormField(controller: _grade, decoration: const InputDecoration(labelText: 'Phân loại / hạng (nếu có)')),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Số lượng bán *'),
                validator: (v) {
                  final n = Format.parse(v);
                  return (n == null || n <= 0) ? 'Nhập số lớn hơn 0' : null;
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: _unit,
                decoration: const InputDecoration(labelText: 'Đơn vị *'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Nhập đơn vị' : null,
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Đơn giá *', suffixText: Format.currency),
            validator: (v) {
              final n = Format.parse(v);
              return (n == null || n < 0) ? 'Nhập đơn giá hợp lệ' : null;
            },
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(labelText: 'Thành tiền'),
            child: Text(total == null ? '-' : '${Format.money(total)} ${Format.currency}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextFormField(
                controller: _paid,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Đã thanh toán', suffixText: Format.currency),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final n = Format.parse(v);
                  if (n == null || n < 0) return 'Số tiền không hợp lệ';
                  if (total != null && n > total) return 'Không được lớn hơn thành tiền';
                  return null;
                },
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                onPressed: total == null ? null : () => _paid.text = Format.qty(total),
                child: const Text('Thanh toán đủ'),
              ),
            ),
          ]),
          Padding(padding: const EdgeInsets.only(top: 6), child: Text('Trạng thái: $_statusText')),
          const SizedBox(height: 12),
          TextFormField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Ghi chú')),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Lưu'),
          ),
        ]),
      ),
    );
  }
}
