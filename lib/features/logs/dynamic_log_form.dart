import 'package:flutter/material.dart';

import '../../core/format.dart';
import 'log_models.dart';

/// Builds the specialized part of a log form from field definitions (table log_fields).
/// Use a GlobalKey<DynamicLogFormState> to call validate(), collect(), setValues(), setServerErrors().
class DynamicLogForm extends StatefulWidget {
  final List<LogField> fields;
  final Map<String, dynamic> initial;

  const DynamicLogForm({super.key, required this.fields, this.initial = const {}});

  @override
  State<DynamicLogForm> createState() => DynamicLogFormState();
}

class DynamicLogFormState extends State<DynamicLogForm> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _ctrl = {};
  final Map<String, dynamic> _val = {}; // select / date / boolean / multiselect values
  Map<String, String> _serverErrors = {};

  bool _isTextual(LogField f) => f.type == 'text' || f.type == 'textarea' || f.type == 'number';

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final init = widget.initial[f.key];
      if (_isTextual(f)) {
        _ctrl[f.key] = TextEditingController(text: init?.toString() ?? '');
      } else if (f.type == 'multiselect') {
        _val[f.key] = init is List ? init.map((e) => e.toString()).toList() : <String>[];
      } else {
        _val[f.key] = init;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// True when all fields are valid.
  bool validate() {
    _serverErrors = {};
    return _formKey.currentState?.validate() ?? false;
  }

  /// Show server errors (keys like "data.method") next to the matching fields.
  void setServerErrors(Map<String, String> errors) {
    final mapped = <String, String>{};
    errors.forEach((k, v) {
      if (k.startsWith('data.')) mapped[k.substring(5)] = v;
    });
    if (mapped.isEmpty) return;
    setState(() => _serverErrors = mapped);
    WidgetsBinding.instance.addPostFrameCallback((_) => _formKey.currentState?.validate());
  }

  /// The {field_key: value} map sent to the API.
  Map<String, dynamic> collect() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      if (_isTextual(f)) {
        final t = _ctrl[f.key]!.text.trim();
        if (t.isEmpty) continue;
        out[f.key] = f.type == 'number' ? (Format.parse(t) ?? t) : t;
      } else if (f.type == 'boolean') {
        out[f.key] = _val[f.key] == true;
      } else if (f.type == 'multiselect') {
        final l = _val[f.key] as List<String>;
        if (l.isNotEmpty) out[f.key] = List<String>.from(l);
      } else if (_val[f.key] != null && '${_val[f.key]}'.isNotEmpty) {
        out[f.key] = _val[f.key];
      }
    }
    return out;
  }

  /// Pre-fill fields (used by voice input).
  void setValues(Map<String, dynamic> values) {
    setState(() {
      for (final f in widget.fields) {
        if (!values.containsKey(f.key)) continue;
        final v = values[f.key];
        if (_isTextual(f)) {
          _ctrl[f.key]!.text = v?.toString() ?? '';
        } else if (f.type == 'multiselect') {
          _val[f.key] = v is List ? v.map((e) => e.toString()).toList() : <String>[];
        } else {
          _val[f.key] = v;
        }
      }
    });
  }

  String _label(LogField f) => f.required ? '${f.label} *' : f.label;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        children: [
          for (final f in widget.fields)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: _buildField(f)),
        ],
      ),
    );
  }

  Widget _buildField(LogField f) {
    switch (f.type) {
      case 'number':
      case 'text':
      case 'textarea':
        return TextFormField(
          controller: _ctrl[f.key],
          maxLines: f.type == 'textarea' ? 3 : 1,
          keyboardType: f.type == 'number'
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.text,
          decoration: InputDecoration(labelText: _label(f), suffixText: f.unit),
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return f.required ? 'Bắt buộc nhập' : _serverErrors[f.key];
            if (f.type == 'number' && Format.parse(t) == null) return 'Nhập một số';
            return _serverErrors[f.key];
          },
        );

      case 'select':
        final opts = f.options ?? const <String>[];
        final current = opts.contains(_val[f.key]) ? _val[f.key] as String : null;
        return DropdownButtonFormField<String>(
          key: ValueKey('sel_${f.key}_$current'),
          value: current,
          isExpanded: true,
          decoration: InputDecoration(labelText: _label(f)),
          items: opts.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
          onChanged: (v) => setState(() => _val[f.key] = v),
          validator: (v) => (f.required && v == null) ? 'Bắt buộc chọn' : _serverErrors[f.key],
        );

      case 'multiselect':
        final opts = f.options ?? const <String>[];
        final selected = _val[f.key] as List<String>;
        return FormField<List<String>>(
          key: ValueKey('multi_${f.key}_${selected.join('|')}'),
          initialValue: List<String>.from(selected),
          validator: (v) => (f.required && (v == null || v.isEmpty)) ? 'Bắt buộc chọn' : _serverErrors[f.key],
          builder: (state) => InputDecorator(
            decoration: InputDecoration(labelText: _label(f), errorText: state.errorText),
            child: Wrap(
              spacing: 8,
              children: [
                for (final o in opts)
                  FilterChip(
                    label: Text(o),
                    selected: selected.contains(o),
                    onSelected: (on) => setState(() {
                      if (on) {
                        selected.add(o);
                      } else {
                        selected.remove(o);
                      }
                    }),
                  ),
              ],
            ),
          ),
        );

      case 'date':
        return FormField<String>(
          key: ValueKey('date_${f.key}_${_val[f.key]}'),
          initialValue: _val[f.key] as String?,
          validator: (v) => (f.required && (v == null || v.isEmpty)) ? 'Bắt buộc chọn' : _serverErrors[f.key],
          builder: (state) => InkWell(
            onTap: () async {
              final init = DateTime.tryParse(state.value ?? '') ?? DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: init,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) setState(() => _val[f.key] = Format.date(picked));
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: _label(f),
                errorText: state.errorText,
                suffixIcon: const Icon(Icons.calendar_today),
              ),
              child: Text(state.value ?? 'Chọn ngày'),
            ),
          ),
        );

      case 'boolean':
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          value: _val[f.key] == true,
          onChanged: (v) => setState(() => _val[f.key] = v),
        );

      default:
        return Text('Loại trường chưa được hỗ trợ: ${f.type}');
    }
  }
}
