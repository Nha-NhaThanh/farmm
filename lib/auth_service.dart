
import 'dart:convert';
import 'package:http/http.dart' as http;


const String baseUrl = 'http://10.0.2.2/farm_api/public/api.php';
//const String baseUrl = 'http://192.168.1.4/farm_api/public/api.php';

class AuthService {
  static Future<Map<String, dynamic>> send({
    required String action,
    required String username,
    required String password,
    String? fullName,
  }) async {
    final response = await http.post(
      Uri.parse(baseUrl),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'action': action,
        'username': username,
        'password': password,
        if (fullName != null) 'full_name': fullName,
      }),
    );

    final result = jsonDecode(response.body) as Map<String, dynamic>;

    if (response.statusCode >= 200 &&
        response.statusCode < 300 &&
        result['success'] == true) {

      return result;
    }

    throw Exception(result['message'] ?? 'Có lỗi xảy ra');
  }
}
