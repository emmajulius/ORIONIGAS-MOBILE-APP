import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  /// Shared Orioni Gas site. Used for images and website pages.
  static const String origin = String.fromEnvironment(
    'API_ORIGIN',
    defaultValue: 'https://orionigas.com',
  );

  /// Mobile API. Mobile clients use /api/mobile/v1, the website uses /api/web/v1.
  static const String mobileBaseUrl = String.fromEnvironment(
    'API_BASE',
    defaultValue: 'https://orionigas.com/api/mobile/v1',
  );

  /// Unversioned /api, used only while a server has not deployed /api/mobile/v1.
  static const String legacyBaseUrl = String.fromEnvironment(
    'API_LEGACY_BASE',
    defaultValue: '$origin/api',
  );

  static String _baseUrl = mobileBaseUrl;
  static String get baseUrl => _baseUrl;
  static bool get usingMobileApi => _baseUrl == mobileBaseUrl;

  /// Call once before the app starts.
  static Future<void> resolveBaseUrl() async {
    if (mobileBaseUrl == legacyBaseUrl) return;
    try {
      final response = await http
          .get(Uri.parse('$mobileBaseUrl/categories'), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200 && jsonDecode(response.body) is Map) {
        _baseUrl = mobileBaseUrl;
        return;
      }
    } catch (_) {}
    _baseUrl = legacyBaseUrl;
  }

  Future<Map<String, String>> _getHeaders() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<http.Response> get(String endpoint) async {
    final headers = await _getHeaders();
    return http.get(Uri.parse('$baseUrl$endpoint'), headers: headers);
  }

  Future<http.Response> post(String endpoint, Map<String, dynamic> data) async {
    final headers = await _getHeaders();
    return http.post(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: jsonEncode(data),
    );
  }

  /// Multipart POST for registration uploads (e.g. vendor business license PDF).
  /// Prefer [fileBytes] on web (paths are unavailable); [files] uses disk paths on mobile.
  Future<http.Response> postMultipart(
    String endpoint,
    Map<String, String> fields, {
    Map<String, String>? files,
    Map<String, ({List<int> bytes, String filename})>? fileBytes,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$endpoint'));
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    if (files != null) {
      for (final entry in files.entries) {
        request.files.add(await http.MultipartFile.fromPath(entry.key, entry.value));
      }
    }
    if (fileBytes != null) {
      for (final entry in fileBytes.entries) {
        request.files.add(http.MultipartFile.fromBytes(
          entry.key,
          entry.value.bytes,
          filename: entry.value.filename,
        ));
      }
    }
    final streamed = await request.send();
    return http.Response.fromStream(streamed);
  }

  Future<http.Response> patch(String endpoint, Map<String, dynamic> data) async {
    final headers = await _getHeaders();
    return http.patch(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: jsonEncode(data),
    );
  }

  Future<http.Response> delete(String endpoint) async {
    final headers = await _getHeaders();
    return http.delete(Uri.parse('$baseUrl$endpoint'), headers: headers);
  }

  Future<http.Response> deleteWithBody(String endpoint, Map<String, dynamic> data) async {
    final headers = await _getHeaders();
    return http.delete(
      Uri.parse('$baseUrl$endpoint'),
      headers: headers,
      body: jsonEncode(data),
    );
  }

  static String messageFrom(http.Response response, {String fallback = 'Request failed'}) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map) {
        if (data['message'] is String && (data['message'] as String).isNotEmpty) {
          return data['message'] as String;
        }
        if (data['error'] is String && (data['error'] as String).isNotEmpty) {
          return data['error'] as String;
        }
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) return first.first.toString();
          return first.toString();
        }
      }
    } catch (_) {}
    return '$fallback (${response.statusCode})';
  }

  static String? productImageUrl(dynamic product) {
    if (product is! Map) return null;
    final images = product['images'];
    if (images is List && images.isNotEmpty) {
      final path = images.first['image_path']?.toString();
      if (path == null || path.isEmpty) return null;
      if (path.startsWith('http')) return path;
      return '$origin/product-images/$path';
    }
    return null;
  }

  static String pageUrl(String path) {
    if (path.startsWith('http')) return path;
    final normalized = path.startsWith('/') ? path : '/$path';
    return '$origin$normalized';
  }
}
