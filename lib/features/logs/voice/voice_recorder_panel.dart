import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../../core/api_client.dart' show ApiException;
import '../log_models.dart';
import 'slu_client.dart';

enum _Phase { idle, recording, paused, processing }

/// Voice Input -> (Pause / Resume) -> Submit. On submit the audio is sent to the
/// SLU service and the recognised values are handed to [onResult].
class VoiceRecorderPanel extends StatefulWidget {
  final LogType type;
  final void Function(VoiceResult result) onResult;

  const VoiceRecorderPanel({super.key, required this.type, required this.onResult});

  @override
  State<VoiceRecorderPanel> createState() => _VoiceRecorderPanelState();
}

class _VoiceRecorderPanelState extends State<VoiceRecorderPanel> {
  final _recorder = AudioRecorder();
  final _slu = SluClient();

  _Phase _phase = _Phase.idle;
  Duration _elapsed = Duration.zero;
  Timer? _timer;
  String? _path; // recording waiting to be sent (kept if sending fails, so the user can retry)
  String? _error;
  VoiceResult? _last;

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _deleteFile();
    super.dispose();
  }

  void _deleteFile() {
    final p = _path;
    _path = null;
    if (p != null) {
      File(p).delete().catchError((_) => File(p));
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  Future<void> _start() async {
    setState(() => _error = null);
    try {
      if (!await _recorder.hasPermission()) {
        setState(() => _error = 'Microphone permission was denied. Enable it in the phone settings.');
        return;
      }
      _deleteFile();
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/log_${DateTime.now().millisecondsSinceEpoch}.wav';
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1),
        path: path,
      );
      _path = path;
      _elapsed = Duration.zero;
      _last = null;
      setState(() => _phase = _Phase.recording);
      _startTimer();
    } catch (e) {
      setState(() => _error = 'Could not start recording: $e');
    }
  }

  Future<void> _pause() async {
    try {
      await _recorder.pause();
      _timer?.cancel();
      setState(() => _phase = _Phase.paused);
    } catch (e) {
      setState(() => _error = 'Could not pause: $e');
    }
  }

  Future<void> _resume() async {
    try {
      await _recorder.resume();
      setState(() => _phase = _Phase.recording);
      _startTimer();
    } catch (e) {
      setState(() => _error = 'Could not resume: $e');
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    try {
      await _recorder.cancel();
    } catch (_) {}
    _deleteFile();
    setState(() {
      _phase = _Phase.idle;
      _elapsed = Duration.zero;
    });
  }

  /// Stop recording (if still running) and send the audio to the model.
  Future<void> _submit() async {
    _timer?.cancel();
    setState(() {
      _phase = _Phase.processing;
      _error = null;
    });
    try {
      if (await _recorder.isRecording() || await _recorder.isPaused()) {
        _path = await _recorder.stop() ?? _path;
      }
      final path = _path;
      if (path == null) throw ApiException('No recording found.');

      final result = await _slu.process(audioPath: path, type: widget.type);
      _deleteFile(); // do not keep voice recordings on the phone
      if (!mounted) return;
      setState(() {
        _last = result;
        _phase = _Phase.idle;
      });
      widget.onResult(result);
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _phase = _Phase.idle; // recording is kept: "Retry sending" is shown
      });
    } catch (e) {
      if (mounted) setState(() {
        _error = 'Voice processing failed: $e';
        _phase = _Phase.idle;
      });
    }
  }

  String get _time {
    final m = _elapsed.inMinutes.toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.mic, color: scheme.primary),
            const SizedBox(width: 8),
            const Text('Nhập bằng giọng nói', style: TextStyle(fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 10),
          ..._controls(scheme),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
          if (_last != null) ..._resultInfo(),
        ]),
      ),
    );
  }

  List<Widget> _controls(ColorScheme scheme) {
    switch (_phase) {
      case _Phase.idle:
        return [
          Wrap(spacing: 8, children: [
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.mic),
              label: Text(_last == null ? 'Nói vào microphone' : 'Thử lại'),
            ),
            if (_path != null)
              OutlinedButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.refresh),
                label: const Text('Thử gửi lại'),
              ),
          ]),
        ];
      case _Phase.recording:
      case _Phase.paused:
        final recording = _phase == _Phase.recording;
        return [
          Row(children: [
            Icon(recording ? Icons.fiber_manual_record : Icons.pause_circle_outline,
                color: recording ? scheme.error : scheme.outline, size: 18),
            const SizedBox(width: 6),
            Text('${recording ? 'Đang ghi âm' : 'Đã tạm dừng'}  $_time'),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: recording ? _pause : _resume,
              icon: Icon(recording ? Icons.pause : Icons.play_arrow),
              label: Text(recording ? 'Dừng' : 'Tiếp tục'),
            ),
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.check),
              label: const Text('Xác nhận'),
            ),
            TextButton(onPressed: _cancel, child: const Text('Hủy')),
          ]),
        ];
      case _Phase.processing:
        return [
          const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const Text('Đang ghi âm...'),
        ];
    }
  }

  List<Widget> _resultInfo() {
    final r = _last!;
    return [
      const SizedBox(height: 10),
      if (r.transcript.isNotEmpty)
        Text('Nghe: "${r.transcript}"', style: const TextStyle(fontStyle: FontStyle.italic)),
      const SizedBox(height: 4),
      Text('${r.values.length} Các trường đã được điền. Vui lòng kiểm tra lại các trường bên dưới trước khi lưu..'),
      if (r.ignored.isNotEmpty)
        Text('Không khớp: ${r.ignored.join(', ')}',
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ];
  }
}
