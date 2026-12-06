import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  String? _token;
  Map<String, dynamic>? _user;
  String? _role;
  bool _isLoading = false;
  String? _error;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  String? get role => _role;
  bool get isAuthenticated => _token != null;
  bool get isVendor => _role?.toLowerCase() == 'vendor';
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get homeRoute => isVendor ? '/vendor-home' : '/home';

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    _role = prefs.getString('user_role');
    final userJson = prefs.getString('user_data');
    if (userJson != null) {
      _user = json.decode(userJson);
    }
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (_token != null) {
      await prefs.setString('auth_token', _token!);
    }
    if (_role != null) {
      await prefs.setString('user_role', _role!);
    }
    if (_user != null) {
      await prefs.setString('user_data', json.encode(_user));
    }
  }

  void _applySession(Map<String, dynamic> data) {
    _token = data['token']?.toString();
    _user = Map<String, dynamic>.from(data['user'] as Map);
    _role = _user?['role']?.toString();
  }

  Future<bool> login(String login, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.post('/login', {
        'login': login,
        'password': password,
      });

      if (response.statusCode == 200) {
        _applySession(jsonDecode(response.body) as Map<String, dynamic>);
        await _persist();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _error = ApiService.messageFrom(response, fallback: 'Invalid credentials');
    } catch (e) {
      _error = 'Could not reach the server.';
      debugPrint('Login error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  /// `otp` when a code was sent, `done` when the account was created, null on failure.
  /// Live servers without the OTP routes fall back to an immediate register call.
  /// Optional license PDF via [licensePath] (mobile) or [licenseBytes] (web).
  Future<String?> startRegistration(
    Map<String, dynamic> data, {
    String? licensePath,
    List<int>? licenseBytes,
    String? licenseFilename,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final otp = await _registerRequest(
        '/register/otp',
        data,
        licensePath: licensePath,
        licenseBytes: licenseBytes,
        licenseFilename: licenseFilename,
      );
      if (otp.statusCode == 200 || otp.statusCode == 201) {
        _isLoading = false;
        notifyListeners();
        return 'otp';
      }
      if (otp.statusCode != 404 && otp.statusCode != 405) {
        _error = ApiService.messageFrom(otp, fallback: 'Registration failed');
        _isLoading = false;
        notifyListeners();
        return null;
      }

      final fallback = Map<String, dynamic>.from(data);
      if (fallback['user_type'] == 'Vendor') {
        fallback.putIfAbsent('address', () => 'Default Address');
        fallback.putIfAbsent('region', () => 'Default Region');
        fallback.putIfAbsent('district', () => 'Default District');
      }
      final response = await _registerRequest(
        '/register',
        fallback,
        licensePath: licensePath,
        licenseBytes: licenseBytes,
        licenseFilename: licenseFilename,
      );
      if (response.statusCode == 201 || response.statusCode == 200) {
        _applySession(jsonDecode(response.body) as Map<String, dynamic>);
        await _persist();
        _isLoading = false;
        notifyListeners();
        return 'done';
      }
      _error = ApiService.messageFrom(response, fallback: 'Registration failed');
    } catch (e) {
      _error = 'Could not reach the server.';
      debugPrint('Register error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return null;
  }

  Future<http.Response> _registerRequest(
    String endpoint,
    Map<String, dynamic> data, {
    String? licensePath,
    List<int>? licenseBytes,
    String? licenseFilename,
  }) {
    final path = (licensePath != null && licensePath.isNotEmpty) ? licensePath : null;
    final bytes = (licenseBytes != null && licenseBytes.isNotEmpty) ? licenseBytes : null;
    if (path == null && bytes == null) {
      return _apiService.post(endpoint, data);
    }
    final fields = <String, String>{};
    data.forEach((key, value) {
      if (value != null) fields[key] = value.toString();
    });
    return _apiService.postMultipart(
      endpoint,
      fields,
      files: path == null ? null : {'business_license': path},
      fileBytes: bytes == null
          ? null
          : {
              'business_license': (
                bytes: bytes,
                filename: licenseFilename ?? 'business_license.pdf',
              ),
            },
    );
  }

  Future<bool> verifyRegistration(String phone, String otp) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.post('/register/verify', {
        'phone_number': phone,
        'otp': otp,
      });
      if (response.statusCode == 201 || response.statusCode == 200) {
        _applySession(jsonDecode(response.body) as Map<String, dynamic>);
        await _persist();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _error = ApiService.messageFrom(response, fallback: 'Invalid or expired OTP');
    } catch (e) {
      _error = 'Could not reach the server.';
      debugPrint('Verify registration error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> updateProfile(Map<String, dynamic> data) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.post('/profile', data);
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        _user = Map<String, dynamic>.from(body['user'] as Map);
        _role = _user?['role']?.toString() ?? _role;
        await _persist();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _error = ApiService.messageFrom(response, fallback: 'Could not update profile');
    } catch (e) {
      _error = 'Could not reach the server.';
      debugPrint('Profile update error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<Map<String, dynamic>?> fetchProfile() async {
    try {
      final response = await _apiService.get('/profile');
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('Profile fetch error: $e');
    }
    return null;
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _apiService.post('/logout', {});
    } catch (e) {
      debugPrint('Logout error: $e');
    }
    await _clearLocalSession();
    _isLoading = false;
    notifyListeners();
  }

  /// Permanently deletes the signed-in account on the server, then clears local session.
  /// Returns null on success, or an error message on failure.
  Future<String?> deleteAccount(String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      // Prefer REST DELETE; fall back to POST for older hosts/proxies.
      var response = await _apiService.deleteWithBody('/account', {'password': password});
      if (response.statusCode == 404 || response.statusCode == 405) {
        response = await _apiService.post('/account/delete', {'password': password});
      }

      if (response.statusCode == 200) {
        await _clearLocalSession();
        _isLoading = false;
        notifyListeners();
        return null;
      }
      _error = ApiService.messageFrom(response, fallback: 'Could not delete account');
    } catch (e) {
      _error = 'Could not reach the server.';
      debugPrint('Delete account error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return _error;
  }

  Future<void> _clearLocalSession() async {
    _token = null;
    _user = null;
    _role = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_role');
    await prefs.remove('user_data');
  }

  Future<bool> checkAuthStatus() async {
    if (_token == null) return false;
    try {
      final response = await _apiService.get('/user');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map<String, dynamic>) {
          _user = body;
          _role = body['role']?.toString() ?? _role;
          await _persist();
        }
        notifyListeners();
        return true;
      }
      if (response.statusCode == 401) {
        await logout();
      }
    } catch (e) {
      debugPrint('Auth status check error: $e');
    }
    return _token != null;
  }
}
