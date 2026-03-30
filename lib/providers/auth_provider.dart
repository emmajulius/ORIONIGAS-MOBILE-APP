import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class AuthProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  String? _token;
  Map<String, dynamic>? _user;
  String? _role;
  bool _isLoading = false;

  String? get token => _token;
  Map<String, dynamic>? get user => _user;
  String? get role => _role;
  bool get isAuthenticated => _token != null;
  bool get isVendor => _role?.toLowerCase() == 'vendor';
  bool get isLoading => _isLoading;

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

  Future<bool> login(String login, String password) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.post('/login', {
        'login': login,
        'password': password,
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _token = data['token'];
        _user = data['user'];
        _role = _user?['role'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
        if (_role != null) {
          await prefs.setString('user_role', _role!);
        }
        await prefs.setString('user_data', json.encode(_user));

        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Login error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<bool> register(Map<String, dynamic> data) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.post('/register', data);
      
      if (response.statusCode == 201) {
        final resData = jsonDecode(response.body);
        _token = resData['token'];
        _user = resData['user'];
        _role = _user?['role'];

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('auth_token', _token!);
        if (_role != null) {
          await prefs.setString('user_role', _role!);
        }
        await prefs.setString('user_data', json.encode(_user));

        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        debugPrint('Register failed with status: ${response.statusCode}');
        debugPrint('Response: ${response.body}');
      }
    } catch (e) {
      debugPrint('Register error: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _apiService.post('/logout', {});
      _token = null;
      _user = null;
      _role = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('user_role');
      await prefs.remove('user_data');
    } catch (e) {
      debugPrint('Logout error: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> checkAuthStatus() async {
    try {
      final response = await _apiService.get('/user');
      if (response.statusCode == 200) {
        _user = jsonDecode(response.body);
        // Role might need refreshing if not in /user response
        notifyListeners();
      } else {
        await logout();
      }
    } catch (e) {
      debugPrint('Auth status check error: $e');
    }
  }
}
