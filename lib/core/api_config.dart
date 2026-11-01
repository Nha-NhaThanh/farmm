/// One place for server addresses.
/// Android emulator  -> 10.0.2.2 (the emulator's alias for your PC's localhost)
/// Physical phone    -> your PC's LAN IP, e.g. http://192.168.1.10/farm_api/public
class ApiConfig {
  static const String host = 'http://192.168.1.6/farm_api/public';
  //static const String host = 'http://10.0.2.2/farm_api/public';
  static const String authUrl = '$host/api.php'; // your existing login/register endpoint
  static const String apiBase = '$host/v1'; // data API
}
