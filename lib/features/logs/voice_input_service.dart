import 'log_models.dart';

class VoiceResult {
  /// Parsed answers keyed by LogField.key, e.g. {"method": "manual", "labor_count": 3}
  final Map<String, dynamic> values;
  final String transcript;
  const VoiceResult({required this.values, required this.transcript});
}

/// FUTURE SPEECH-TO-TEXT HOOK.
///
/// Implement this later with any STT model (on-device or server):
///   1. record audio  2. transcribe  3. map the text to the form's fields
///      (use LogField.label / sttHint to guide the parser)  4. return a VoiceResult.
/// Pass the implementation to LogFormScreen(voice: ...). The screen then shows a
/// "Fill by voice" button, pre-fills the form, and saves input_source = 'voice'
/// plus the transcript. Nothing else in the app has to change.
abstract class VoiceInputService {
  Future<VoiceResult?> fillForm(LogType type);
}
