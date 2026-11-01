
import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import 'profile_model.dart';
import 'profile_repository.dart';

class ProfileScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const ProfileScreen({super.key, required this.onLogout});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _genders = ['male', 'female', 'other'];

  final _formKey = GlobalKey<FormState>();
  final _repo = ProfileRepository();

  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _district = TextEditingController();
  final _province = TextEditingController();
  final _country = TextEditingController();

  Profile? _profile;
  String? _dob; // yyyy-MM-dd
  String? _gender;
  String? _loadError;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _fullName,
      _phone,
      _address,
      _district,
      _province,
      _country,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      _apply(await _repo.get());
    } on ApiException catch (e) {
      _loadError = e.message;
    }

    if (mounted) setState(() => _loading = false);
  }

  void _apply(Profile p) {
    _profile = p;
    _fullName.text = p.fullName;
    _phone.text = p.phone ?? '';
    _address.text = p.addressLine ?? '';
    _district.text = p.district ?? '';
    _province.text = p.province ?? '';
    _country.text = p.country ?? '';
    _dob = p.dateOfBirth;
    _gender = p.gender;
  }

  Future<void> _pickDob() async {
    final initial = _dob != null ? DateTime.tryParse(_dob!) : null;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime(1990),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      helpText: 'Chọn ngày sinh',
      cancelText: 'Hủy',
      confirmText: 'Xác nhận',
      fieldLabelText: 'Ngày sinh',
      fieldHintText: 'Ngày/Tháng/Năm',
      locale: const Locale('vi', 'VN'),
    );

    if (picked != null) {
      setState(() {
        _dob = picked.toIso8601String().substring(0, 10);
      });
    }
  }

  String _genderLabel(String gender) {
    switch (gender) {
      case 'male':
        return 'Nam';
      case 'female':
        return 'Nữ';
      case 'other':
        return 'Khác';
      default:
        return gender;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      final updated = await _repo.update({
        'full_name': _fullName.text.trim(),
        'date_of_birth': _dob,
        'gender': _gender,
        'phone': _phone.text.trim(),
        'address_line': _address.text.trim(),
        'district': _district.text.trim(),
        'province': _province.text.trim(),
        'country': _country.text.trim(),
      });

      if (!mounted) return;

      setState(() => _apply(updated));

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lưu hồ sơ thành công'),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ cá nhân'),
        actions: [
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: widget.onLogout,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Không thể tải hồ sơ: $_loadError',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _load,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      )
          : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Tên đăng nhập: ${_profile!.username}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _fullName,
              decoration: const InputDecoration(
                labelText: 'Họ và tên *',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
              (v == null || v.trim().isEmpty)
                  ? 'Vui lòng nhập họ và tên'
                  : null,
            ),
            const SizedBox(height: 12),

            InkWell(
              onTap: _pickDob,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Ngày sinh',
                  border: const OutlineInputBorder(),
                  suffixIcon: const Icon(Icons.calendar_today),
                  helperText: _profile!.age != null
                      ? 'Tuổi: ${_profile!.age}'
                      : null,
                ),
                child: Text(_dob ?? 'Chưa cập nhật'),
              ),
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(
                labelText: 'Giới tính',
                border: OutlineInputBorder(),
              ),
              items: _genders
                  .map(
                    (g) => DropdownMenuItem(
                  value: g,
                  child: Text(_genderLabel(g)),
                ),
              )
                  .toList(),
              onChanged: (v) => setState(() => _gender = v),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Số điện thoại',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _district,
              decoration: const InputDecoration(
                labelText: 'Quận / Huyện',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _province,
              decoration: const InputDecoration(
                labelText: 'Tỉnh / Thành phố',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _country,
              decoration: const InputDecoration(
                labelText: 'Quốc gia',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),

            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              )
                  : const Text('Lưu thay đổi'),
            ),
          ],
        ),
      ),
    );
  }
}
