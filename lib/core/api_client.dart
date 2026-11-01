import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'token_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;

  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  @override
  String toString() => message;
}

/// Every data request goes through here: adds the token, parses JSON,
/// turns errors into [ApiException].
class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  /// Set once in the app root. Called when the server rejects the token (401).
  void Function()? onUnauthorized;

  static const _timeout = Duration(seconds: 15);

  /// Headers needed to load protected images with Image.network.
  static Future<Map<String, String>> authHeaders() async {
    final token = await TokenStorage.read();
    return {if (token != null) 'Authorization': 'Bearer $token'};
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) => _send('GET', path, query: query);
  Future<dynamic> post(String path, Map<String, dynamic> body) => _send('POST', path, body: body);
  Future<dynamic> put(String path, Map<String, dynamic> body) => _send('PUT', path, body: body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  /// Multipart upload of one file (used for photos).
  Future<dynamic> upload(
    String path,
    String filePath, {
    Map<String, String> fields = const {},
    String fileField = 'file',
  }) async {
    final headers = await authHeaders();
    final request = http.MultipartRequest('POST', Uri.parse('${ApiConfig.apiBase}$path'))
      ..headers.addAll({'Accept': 'application/json', ...headers})
      ..fields.addAll(fields)
      ..files.add(await http.MultipartFile.fromPath(fileField, filePath));
    return _execute(request, const Duration(seconds: 90));
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final headers = await authHeaders();
    var uri = Uri.parse('${ApiConfig.apiBase}$path');
    if (query != null && query.isNotEmpty) uri = uri.replace(queryParameters: query);

    final request = http.Request(method, uri)
      ..headers.addAll({'Accept': 'application/json', 'Content-Type': 'application/json', ...headers});
    if (body != null) request.body = jsonEncode(body);
    return _execute(request, _timeout);
  }

  Future<dynamic> _execute(http.BaseRequest request, Duration timeout) async {
    http.Response response;
    try {
      final streamed = await request.send().timeout(timeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException('The server took too long to respond.');
    } on SocketException {
      throw ApiException('Cannot reach the server. Check your connection.');
    } on http.ClientException {
      throw ApiException('Cannot reach the server. Check your connection.');
    }

    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        throw ApiException('Unexpected response from the server.', statusCode: response.statusCode);
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) return decoded;

    if (response.statusCode == 401) onUnauthorized?.call();

    final map = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    final fields = <String, String>{};
    if (map['fields'] is Map) {
      (map['fields'] as Map).forEach((k, v) => fields[k.toString()] = v.toString());
    }
    throw ApiException(
      (map['error'] ?? map['message'] ?? 'Something went wrong (${response.statusCode}).').toString(),
      statusCode: response.statusCode,
      fieldErrors: fields,
    );
  }
}
