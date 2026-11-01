import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api_client.dart';
import '../../core/api_config.dart';
import 'log_models.dart';
import 'log_repository.dart';

/// Photos picked on this screen but not uploaded yet (uploaded after the log is saved).
class PhotoController extends ChangeNotifier {
  final List<XFile> pending = [];

  void add(Iterable<XFile> files) {
    pending.addAll(files);
    notifyListeners();
  }

  void removeAt(int i) {
    pending.removeAt(i);
    notifyListeners();
  }
}

class PhotoSection extends StatefulWidget {
  final PhotoController controller;
  final List<Attachment> existing;
  const PhotoSection({super.key, required this.controller, this.existing = const []});

  @override
  State<PhotoSection> createState() => _PhotoSectionState();
}

class _PhotoSectionState extends State<PhotoSection> {
  static const _maxPhotos = 20;
  final _picker = ImagePicker();
  final _repo = LogRepository();
  late final List<Attachment> _existing = List.of(widget.existing);
  late final Future<Map<String, String>> _headers = ApiClient.authHeaders();

  int get _count => _existing.length + widget.controller.pending.length;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final List<XFile> files;
      if (source == ImageSource.gallery) {
        files = await _picker.pickMultiImage(imageQuality: 80, maxWidth: 1600);
      } else {
        final f = await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 1600);
        files = f == null ? [] : [f];
      }
      if (files.isEmpty) return;
      final room = _maxPhotos - _count;
      if (files.length > room) _snack('Mỗi nhật ký tối đa $_maxPhotos ảnh.');
      widget.controller.add(files.take(room < 0 ? 0 : room));
    } catch (e) {
      _snack('Không thể chọn ảnh: $e');
    }
  }

  Future<void> _deleteExisting(Attachment a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xóa ảnh này?'),
        content: const Text('Ảnh sẽ bị xóa ngay lập tức.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.deletePhoto(a.id);
      if (mounted) setState(() => _existing.remove(a));
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  void _view(Widget image) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: InteractiveViewer(child: image),
      ),
    );
  }

  Widget _thumb({required Widget image, required VoidCallback onOpen, required VoidCallback onRemove}) {
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: InkWell(onTap: onOpen, child: image),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: InkWell(
            onTap: onRemove,
            child: const CircleAvatar(radius: 12, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Hình ảnh', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('Ảnh minh chứng tình trạng thực tế ($_count/$_maxPhotos)', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in _existing)
              FutureBuilder<Map<String, String>>(
                future: _headers,
                builder: (context, snap) {
                  final img = snap.hasData
                      ? Image.network(
                          '${ApiConfig.apiBase}${a.url}',
                          headers: snap.data,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image)),
                        )
                      : const Center(child: CircularProgressIndicator(strokeWidth: 2));
                  return _thumb(image: img, onOpen: () => _view(img), onRemove: () => _deleteExisting(a));
                },
              ),
            for (var i = 0; i < widget.controller.pending.length; i++)
              Builder(builder: (context) {
                final img = Image.file(File(widget.controller.pending[i].path), fit: BoxFit.cover);
                final index = i;
                return _thumb(image: img, onOpen: () => _view(img), onRemove: () => widget.controller.removeAt(index));
              }),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _count >= _maxPhotos ? null : () => _pick(ImageSource.camera),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Chụp ảnh'),
            ),
            OutlinedButton.icon(
              onPressed: _count >= _maxPhotos ? null : () => _pick(ImageSource.gallery),
              icon: const Icon(Icons.photo_library),
              label: const Text('Thư viện'),
            ),
          ]),
        ]),
      ),
    );
  }
}
