import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'dart:convert';

class VendorProductsScreen extends StatefulWidget {
  const VendorProductsScreen({super.key});

  @override
  State<VendorProductsScreen> createState() => _VendorProductsScreenState();
}

class _VendorProductsScreenState extends State<VendorProductsScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    setState(() => _isLoading = true);
    try {
      final res = await _apiService.get('/vendor/products');
      if (res.statusCode == 200) {
        setState(() {
          _products = jsonDecode(res.body)['data'];
        });
      }
    } catch (e) {
      debugPrint('Error fetching products: $e');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _toggleAvailability(int id, bool currentStatus) async {
    try {
      final res = await _apiService.post('/vendor/products/$id/availability', {
        'availability': !currentStatus,
      });
      if (res.statusCode == 200) {
        _fetchProducts();
      }
    } catch (e) {
      debugPrint('Error toggling availability: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Products'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _products.length,
            itemBuilder: (context, index) {
              final pv = _products[index];
              final product = pv['product'];
              bool isAvailable = pv['availability'] == 1;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  leading: const CircleAvatar(
                    child: Icon(Icons.gas_meter_outlined),
                  ),
                  title: Text(product['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Weight: ${product['weight']}'),
                  trailing: Switch(
                    value: isAvailable,
                    activeColor: Theme.of(context).primaryColor,
                    onChanged: (val) => _toggleAvailability(pv['id'], isAvailable),
                  ),
                ),
              );
            },
          ),
    );
  }
}
