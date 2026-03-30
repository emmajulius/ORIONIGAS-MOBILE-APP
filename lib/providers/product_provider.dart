import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';

class ProductProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<dynamic> _categories = [];
  List<dynamic> _products = [];
  bool _isLoading = false;

  List<dynamic> get categories => _categories;
  List<dynamic> get products => _products;
  bool get isLoading => _isLoading;

  Future<void> fetchCategories() async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.get('/categories');
      if (response.statusCode == 200) {
        _categories = jsonDecode(response.body);
      }
    } catch (e) {
      debugPrint('Error fetching categories: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchProductsByCategoryId(int categoryId) async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.get('/products?category_id=$categoryId');
      if (response.statusCode == 200) {
        _products = jsonDecode(response.body);
      }
    } catch (e) {
      debugPrint('Error fetching products: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchGasCompanies() async {
    _isLoading = true;
    notifyListeners();
    try {
      final response = await _apiService.get('/gas-companies');
      if (response.statusCode == 200) {
        // Implement if needed
      }
    } catch (e) {
       debugPrint('Error fetching gas companies: $e');
    }
    _isLoading = false;
    notifyListeners();
  }
}
