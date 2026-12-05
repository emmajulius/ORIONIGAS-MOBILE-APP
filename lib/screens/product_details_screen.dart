import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../services/localization_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_network_image.dart';
import '../widgets/orion_ui.dart';

class ProductDetailsScreen extends StatefulWidget {
  final dynamic product;
  const ProductDetailsScreen({super.key, required this.product});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int _quantity = 1;
  late Map<String, dynamic> _product;
  final ApiService _api = ApiService();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _product = Map<String, dynamic>.from(widget.product as Map);
    _load();
  }

  Future<void> _load() async {
    final response = await _api.get('/products/${_product['id']}');
    if (!mounted || response.statusCode != 200) return;
    final body = jsonDecode(response.body);
    final product = body is Map ? body['product'] : null;
    if (product is Map) {
      setState(() => _product = Map<String, dynamic>.from(product));
    }
  }

  String _formatPrice(dynamic price) {
    final value = num.tryParse('$price') ?? 0;
    final whole = value.round().toString().replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          (_) => ',',
        );
    return 'TSh $whole';
  }

  Future<void> _addToCart(CartProvider cart) async {
    setState(() => _busy = true);
    final success = await cart.addToCart(_product, _quantity);
    if (!mounted) return;
    setState(() => _busy = false);
    final loc = LocalizationService.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!success) {
      messenger.showSnackBar(SnackBar(content: Text(cart.error ?? 'Could not add to cart')));
      return;
    }
    final navigator = Navigator.of(context);
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${_product['name'] ?? ''} ${loc.translate('added to cart.')}'),
        action: SnackBarAction(label: loc.translate('View cart'), onPressed: () => navigator.pushNamed('/cart')),
      ),
    );
  }

  Future<void> _placeOrder(CartProvider cart) async {
    final loc = LocalizationService.of(context);
    final others = cart.cartItems.where((item) => '${item['product_id']}' != '${_product['id']}').toList();
    if (others.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(loc.translate('Order this item only?')),
          content: Text(loc.translate(
              'Your cart has other items. They will be removed so this order contains only this product.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(loc.translate('Cancel'))),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: Text(loc.translate('Continue'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final success = await cart.replaceWith(_product, _quantity);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(cart.error ?? 'Could not start your order')),
      );
      return;
    }
    Navigator.of(context).pushReplacementNamed('/vendor-selection');
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final loc = LocalizationService.of(context);
    final company = _product['company'] is Map ? _product['company']['name']?.toString() : null;
    final weight = _product['weight']?.toString();
    final category =
        _product['category']?['name']?.toString() ?? _product['category_name']?.toString() ?? 'General';
    final description = (_product['description']?.toString().trim().isNotEmpty == true)
        ? _product['description'].toString()
        : 'High-quality LPG for safe home and business use.';
    final name = _product['name']?.toString() ?? 'Gas Product';
    final unitPrice = num.tryParse('${_product['price']}') ?? 0;

    return Scaffold(
      backgroundColor: AppColors.surfaceSoft,
      appBar: AppBar(
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          AspectRatio(
            aspectRatio: 1.05,
            child: Container(
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppColors.softShadow,
              ),
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: _productImage(),
                      ),
                    ),
                    if (weight != null && weight.isNotEmpty)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.inkStrong,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            weight,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          if (company != null) ...[
            Text(
              company.toUpperCase(),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.2,
                  color: AppColors.inkStrong,
                ),
          ),
          const SizedBox(height: 10),
          Text(
            _formatPrice(unitPrice),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _specTile(Icons.scale_rounded, 'Weight', weight ?? '—')),
              const SizedBox(width: 10),
              Expanded(child: _specTile(Icons.category_outlined, 'Type', category)),
            ],
          ),
          const SizedBox(height: 16),
          OrionSurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Description',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.inkStrong,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: const TextStyle(
                    color: AppColors.muted,
                    height: 1.55,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Quantity',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.inkStrong,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OrionSurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _qtyButton(Icons.remove_rounded, () {
                    if (_quantity > 1) setState(() => _quantity--);
                  }),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '$_quantity',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.inkStrong,
                      ),
                    ),
                  ),
                  _qtyButton(Icons.add_rounded, () => setState(() => _quantity++)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Total  ${_formatPrice(unitPrice * _quantity)}',
            style: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 18,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _addToCart(cartProvider),
                      icon: const Icon(Icons.add_shopping_cart_rounded, size: 20),
                      label: Text(loc.translate('Add to Cart')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryDark,
                        side: const BorderSide(color: AppColors.primary, width: 1.6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OrionGradientButton(
                    label: loc.translate('Place Order'),
                    icon: Icons.local_shipping_outlined,
                    loading: _busy,
                    onPressed: _busy ? null : () => _placeOrder(cartProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _specTile(IconData icon, String label, String value) {
    return OrionSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: AppColors.subtle, fontSize: 11, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _qtyButton(IconData icon, VoidCallback onPressed) {
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: AppColors.primaryDark),
        ),
      ),
    );
  }

  Widget _productImage() {
    return OrionNetworkImage(
      url: ApiService.productImageUrl(_product),
      fit: BoxFit.contain,
      placeholderIcon: Icons.gas_meter_rounded,
      placeholderIconSize: 110,
      placeholderIconColor: AppColors.primary,
      memCacheWidth: 900,
      memCacheHeight: 900,
    );
  }
}
