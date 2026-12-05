import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class ProductProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<dynamic> _categories = [];
  List<dynamic> _companies = [];
  List<dynamic> _products = [];
  bool _isLoading = false;
  String? _error;

  List<dynamic> get categories => _categories;
  List<dynamic> get companies => _companies;
  List<dynamic> get products => _products;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> fetchCategories() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.get('/categories');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        _categories = body is Map ? (body['categories'] as List? ?? []) : (body as List? ?? []);
      } else {
        _error = ApiService.messageFrom(response, fallback: 'Could not load categories');
      }
    } catch (e) {
      _error = 'Could not load categories';
      debugPrint('Error fetching categories: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchGasCompanies() async {
    try {
      final response = await _apiService.get('/gas-companies');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        _companies = body is Map ? (body['gas_companies'] as List? ?? []) : [];
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error fetching gas companies: $e');
    }
  }

  Future<void> fetchProducts({int? categoryId, int? companyId, String? query}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final params = <String, String>{};
      if (categoryId != null) params['category_id'] = '$categoryId';
      if (companyId != null) params['company_id'] = '$companyId';
      if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
      final qs = params.entries.map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}').join('&');
      final response = await _apiService.get(qs.isEmpty ? '/products' : '/products?$qs');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        _products = body is Map ? (body['products'] as List? ?? []) : (body as List? ?? []);
      } else {
        _error = ApiService.messageFrom(response, fallback: 'Could not load products');
      }
    } catch (e) {
      _error = 'Could not load products';
      debugPrint('Error fetching products: $e');
    }
    _isLoading = false;
    notifyListeners();
  }
}
