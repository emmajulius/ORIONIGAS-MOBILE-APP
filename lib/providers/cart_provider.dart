import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CartProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<dynamic> _cartItems = [];
  bool _isLoading = false;

  List<dynamic> get cartItems => _cartItems;
  bool get isLoading => _isLoading;

  Future<void> fetchCart() async {
    final prefs = await SharedPreferences.getInstance();
    final cartStr = prefs.getString('local_cart');
    if (cartStr != null) {
      _cartItems = jsonDecode(cartStr);
      notifyListeners();
    }
  }

  Future<void> _saveCartLocally() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_cart', jsonEncode(_cartItems));
  }

  Future<bool> addToCart(Map<String, dynamic> product, int quantity) async {
    _isLoading = true;
    notifyListeners();
    try {
       final response = await _apiService.post('/cart/add', {
        'product_id': product['id'],
        'quantity': quantity,
      });

      if (response.statusCode == 200) {
        // Success
        // Update local state
        int existingIndex = _cartItems.indexWhere((item) => item['id'] == product['id']);
        if (existingIndex >= 0) {
          _cartItems[existingIndex]['quantity'] += quantity;
        } else {
          _cartItems.add({
            'id': product['id'],
            'name': product['name'],
            'price': product['price'],
            'quantity': quantity,
          });
        }
        await _saveCartLocally();
        
        _isLoading = false;
        notifyListeners();
        return true;
      }
    } catch (e) {
      debugPrint('Error adding to cart: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  Future<void> clearCart() async {
    _cartItems.clear();
    await _saveCartLocally();
    notifyListeners();
  }
}
