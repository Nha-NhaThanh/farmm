import 'package:flutter/material.dart';

import 'log_models.dart';

/// Builds a form from field definitions. Works for any log type, now or in the future.
/// Use a GlobalKey<DynamicLogFormState> to call validate(), collect(), setValues().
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
  final Map<String, dynamic> _val = {}; // select / date / boolean values
  Map<String, String> _serverErrors = {};

  bool _isTextual(LogField f) => f.type == 'text' || f.type == 'textarea' || f.type == 'number';

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final init = widget.initial[f.key];
      if (_isTextual(f)) {
        _ctrl[f.key] = TextEditingController(text: init?.toString() ?? '');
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

  /// Show errors returned by the server next to the matching fields.
  void setServerErrors(Map<String, String> errors) {
    setState(() => _serverErrors = errors);
    WidgetsBinding.instance.addPostFrameCallback((_) => _formKey.currentState?.validate());
  }

  /// The {field_key: value} map that is sent to the API.
  Map<String, dynamic> collect() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      if (_isTextual(f)) {
        final t = _ctrl[f.key]!.text.trim();
        if (t.isEmpty) continue;
        out[f.key] = f.type == 'number' ? (num.tryParse(t) ?? t) : t;
      } else if (f.type == 'boolean') {
        out[f.key] = _val[f.key] == true;
      } else if (_val[f.key] != null && '${_val[f.key]}'.isNotEmpty) {
        out[f.key] = _val[f.key];
      }
    }
    return out;
  }

  /// Pre-fill fields (used by future voice input).
  void setValues(Map<String, dynamic> values) {
    setState(() {
      for (final f in widget.fields) {
        if (!values.containsKey(f.key)) continue;
        final v = values[f.key];
        if (_isTextual(f)) {
          _ctrl[f.key]!.text = v?.toString() ?? '';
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
            if (t.isEmpty) return f.required ? 'Required' : _serverErrors[f.key];
            if (f.type == 'number' && num.tryParse(t) == null) return 'Enter a number';
            return _serverErrors[f.key];
          },
        );

      case 'select':
        final opts = f.options ?? const <String>[];
        final current = opts.contains(_val[f.key]) ? _val[f.key] as String : null;
        return DropdownButtonFormField<String>(
          value: current,
          decoration: InputDecoration(labelText: _label(f)),
          items: opts.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
          onChanged: (v) => setState(() => _val[f.key] = v),
          validator: (v) => (f.required && v == null) ? 'Required' : _serverErrors[f.key],
        );

      case 'date':
        return FormField<String>(
          key: ValueKey('date_${f.key}_${_val[f.key]}'),
          initialValue: _val[f.key] as String?,
          validator: (v) => (f.required && (v == null || v.isEmpty)) ? 'Required' : _serverErrors[f.key],
          builder: (state) => InkWell(
            onTap: () async {
              final init = DateTime.tryParse(state.value ?? '') ?? DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: init,
                firstDate: DateTime(2000),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() => _val[f.key] = picked.toIso8601String().substring(0, 10));
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: _label(f),
                errorText: state.errorText,
                suffixIcon: const Icon(Icons.calendar_today),
              ),
              child: Text(state.value ?? 'Select date'),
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
        return Text('Unsupported field type: ${f.type}');
    }
  }
}
