import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class CartProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  List<dynamic> _cartItems = [];
  bool _isLoading = false;
  String? _error;

  List<dynamic> get cartItems => _cartItems;
  bool get isLoading => _isLoading;
  String? get error => _error;

  int get count => _cartItems.fold<int>(0, (sum, item) {
        return sum + (int.tryParse(item['quantity'].toString()) ?? 0);
      });

  double get total => _cartItems.fold<double>(0, (sum, item) {
        final price = double.tryParse(item['price'].toString()) ?? 0;
        final qty = int.tryParse(item['quantity'].toString()) ?? 1;
        return sum + (price * qty);
      });

  Map<String, dynamic> _normalize(dynamic raw) {
    final product = raw['product'] is Map ? raw['product'] as Map : <String, dynamic>{};
    return {
      'id': raw['id'],
      'product_id': raw['product_id'] ?? product['id'],
      'name': product['name'] ?? raw['name'] ?? 'Gas Product',
      'price': raw['price'] ?? product['price'] ?? 0,
      'quantity': raw['quantity'] ?? 1,
      'weight': product['weight'],
      'image': ApiService.productImageUrl(product),
    };
  }

  Future<void> _loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('local_cart');
    if (raw == null) return;
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      _cartItems = decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
  }

  Future<void> _saveLocal() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_cart', jsonEncode(_cartItems));
  }

  void _upsert(Map<String, dynamic> product, int quantity, Map? serverItem) {
    final productId = serverItem?['product_id'] ?? product['id'];
    final index = _cartItems.indexWhere((item) => item['product_id'] == productId);
    final nextQuantity = serverItem == null
        ? ((index >= 0 ? int.tryParse('${_cartItems[index]['quantity']}') ?? 0 : 0) + quantity)
        : (int.tryParse('${serverItem['quantity']}') ?? quantity);
    final item = {
      'id': serverItem?['id'] ?? productId,
      'product_id': productId,
      'name': product['name'] ?? 'Gas Product',
      'price': serverItem?['price'] ?? product['price'] ?? 0,
      'quantity': nextQuantity,
      'weight': product['weight'],
      'image': ApiService.productImageUrl(product),
    };
    if (index >= 0) {
      _cartItems[index] = item;
    } else {
      _cartItems.add(item);
    }
  }

  Future<void> fetchCart() async {
    if (_cartItems.isEmpty) {
      await _loadLocal();
    }
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.get('/cart');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final data = body is Map ? body['data'] : null;
        if (data is List) {
          _cartItems = data.map(_normalize).toList();
          await _saveLocal();
        }
      }
    } catch (e) {
      debugPrint('Error fetching cart: $e');
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<bool> addToCart(Map<String, dynamic> product, int quantity) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final response = await _apiService.post('/cart/add', {
        'product_id': product['id'],
        'quantity': quantity,
      });

      if (response.statusCode == 200 || response.statusCode == 201) {
        Map? serverItem;
        try {
          final body = jsonDecode(response.body);
          if (body is Map && body['data'] is Map && body['data']['cart_item'] is Map) {
            serverItem = body['data']['cart_item'] as Map;
          }
        } catch (_) {}
        _upsert(product, quantity, serverItem);
        await _saveLocal();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _error = ApiService.messageFrom(response, fallback: 'Could not add to cart');
    } catch (e) {
      _error = 'Could not add to cart';
      debugPrint('Error adding to cart: $e');
    }
    _isLoading = false;
    notifyListeners();
    return false;
  }

  int _indexOf(dynamic cartItemId) {
    return _cartItems.indexWhere(
      (item) => item['id'] == cartItemId || item['product_id'] == cartItemId,
    );
  }

  Future<bool> updateQuantity(dynamic cartItemId, int quantity) async {
    final index = _indexOf(cartItemId);
    try {
      final response = await _apiService.patch('/cart/$cartItemId', {
        'quantity': quantity,
      });
      if (response.statusCode == 200 || response.statusCode == 404 || response.statusCode == 405) {
        if (index >= 0) {
          _cartItems[index]['quantity'] = quantity;
          await _saveLocal();
        }
        notifyListeners();
        return true;
      }
      _error = ApiService.messageFrom(response, fallback: 'Could not update cart');
    } catch (e) {
      if (index >= 0) {
        _cartItems[index]['quantity'] = quantity;
        await _saveLocal();
        notifyListeners();
        return true;
      }
      _error = 'Could not update cart';
    }
    notifyListeners();
    return false;
  }

  Future<bool> removeItem(dynamic cartItemId) async {
    try {
      final response = await _apiService.delete('/cart/$cartItemId');
      if (response.statusCode != 200 && response.statusCode != 404 && response.statusCode != 405) {
        _error = ApiService.messageFrom(response, fallback: 'Could not remove item');
        notifyListeners();
        return false;
      }
    } catch (e) {
      debugPrint('Remove cart item: $e');
    }
    _cartItems.removeWhere((item) => item['id'] == cartItemId || item['product_id'] == cartItemId);
    await _saveLocal();
    notifyListeners();
    return true;
  }

  /// "Place Order": the server checks out the whole cart, so it must hold only this item.
  Future<bool> replaceWith(Map<String, dynamic> product, int quantity) async {
    try {
      final response = await _apiService.post('/cart/clear', {});
      if (response.statusCode != 200 && response.statusCode != 404 && response.statusCode != 405) {
        _error = ApiService.messageFrom(response, fallback: 'Could not prepare your order');
        notifyListeners();
        return false;
      }
      if (response.statusCode != 200) {
        for (final item in List<dynamic>.from(_cartItems)) {
          await _apiService.delete('/cart/${item['id']}');
        }
      }
    } catch (e) {
      _error = 'Could not reach the server.';
      notifyListeners();
      return false;
    }
    _cartItems.clear();
    return addToCart(product, quantity);
  }

  Future<void> clearCart() async {
    try {
      await _apiService.post('/cart/clear', {});
    } catch (e) {
      debugPrint('Error clearing cart: $e');
    }
    _cartItems.clear();
    await _saveLocal();
    notifyListeners();
  }
}
