import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import 'finance_models.dart';
import 'finance_repository.dart';

/// Thêm (income == null) hoặc sửa khoản thu nhập khác. Trả về NĂM của khoản thu khi đã lưu/xóa.
class IncomeFormScreen extends StatefulWidget {
  final int landId;
  final OtherIncome? income;
  final int? initialYear;
  const IncomeFormScreen({super.key, required this.landId, this.income, this.initialYear});

  @override
  State<IncomeFormScreen> createState() => _IncomeFormScreenState();
}

class _IncomeFormScreenState extends State<IncomeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = FinanceRepository();

  late String _date = widget.income?.incomeDate ?? Format.defaultDateFor(widget.initialYear);
  late final _desc = TextEditingController(text: widget.income?.description);
  late final _amount = TextEditingController(text: widget.income == null ? '' : Format.qty(widget.income!.amount));
  bool _saving = false;

  bool get _isEdit => widget.income != null;

  @override
  void dispose() {
    _desc.dispose();
    _amount.dispose();
    super.dispose();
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{
      'income_date': _date,
      'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
      'amount': Format.parse(_amount.text),
    };
    setState(() => _saving = true);
    try {
      final saved = _isEdit ? await _repo.updateIncome(widget.income!.id, body) : await _repo.createIncome(widget.landId, body);
      if (mounted) Navigator.pop<int>(context, saved.incomeYear);
    } on ApiException catch (e) {
      _snack(e.message);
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
        title: const Text('Xóa khoản thu này?'),
        content: const Text('Thao tác này không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.deleteIncome(widget.income!.id);
      if (mounted) Navigator.pop<int>(context, widget.income!.incomeYear);
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Sửa thu nhập khác' : 'Thêm thu nhập khác'),
        actions: [if (_isEdit) IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Xóa', onPressed: _delete)],
      ),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày *', suffixIcon: Icon(Icons.calendar_today)),
              child: Text(_date),
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(controller: _desc, decoration: const InputDecoration(labelText: 'Mô tả (VD: bán bao bì, phụ phẩm...)')),
          const SizedBox(height: 12),
          TextFormField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Số tiền *', suffixText: Format.currency),
            validator: (v) {
              final n = Format.parse(v);
              return (n == null || n < 0) ? 'Nhập số tiền hợp lệ' : null;
            },
          ),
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
