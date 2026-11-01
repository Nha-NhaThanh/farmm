/// Settings for the speech (STT + SLU) service.
/// Reached from the phone over Wi-Fi, so the phone and the PC must be on the same network.
class SluConfig {
  static const bool enabled = true; // false hides the voice panel everywhere

  static const String baseUrl = 'http://192.168.1.5:8000';
  static const String path = '/process'; // <-- change to your real endpoint path
  static const String audioField = 'audio'; // multipart field name of the audio file
  static const Duration timeout = Duration(seconds: 60);
}
