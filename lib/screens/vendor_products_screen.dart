import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_network_image.dart';
import '../widgets/orion_ui.dart';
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
          _products = jsonDecode(res.body)['data'] as List? ?? [];
        });
        if (mounted) {
          await OrionNetworkImage.prefetch(
            context,
            _products.map((pv) => ApiService.productImageUrl(pv is Map ? pv['product'] : null)),
          );
        }
      }
    } catch (e) {
      debugPrint('Error fetching products: $e');
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _remove(dynamic id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Remove product?'),
        content: const Text('This product will be removed from your inventory.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await _apiService.delete('/vendor/products/$id');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ApiService.messageFrom(res, fallback: 'Could not remove product'))),
    );
    if (res.statusCode == 200) _fetchProducts();
  }

  Future<void> _addProduct() async {
    final catalogRes = await _apiService.get('/products');
    if (!mounted) return;
    if (catalogRes.statusCode != 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiService.messageFrom(catalogRes))),
      );
      return;
    }
    final catalog = (jsonDecode(catalogRes.body)['products'] as List?) ?? [];
    final stocked = _products.map((pv) => pv['product']?['id']).toSet();
    final available = catalog.where((p) => !stocked.contains(p['id'])).toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Every catalog product is already in your inventory.')),
      );
      return;
    }

    final selected = await showModalBottomSheet<dynamic>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: available.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
          itemBuilder: (context, index) {
            final product = available[index];
            final image = ApiService.productImageUrl(product);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              leading: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                clipBehavior: Clip.antiAlias,
                child: OrionNetworkImage(
                  url: image,
                  fit: BoxFit.contain,
                  placeholderIcon: Icons.propane_tank_outlined,
                  placeholderIconSize: 24,
                  placeholderIconColor: AppColors.primary,
                  memCacheWidth: 144,
                  memCacheHeight: 144,
                ),
              ),
              title: Text(product['name']?.toString() ?? 'Product', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                if (product['company']?['name'] != null) product['company']['name'].toString(),
                if (product['weight'] != null) '${product['weight']}',
                'TSH ${product['price'] ?? ''}',
              ].join(' · ')),
              onTap: () => Navigator.pop(context, product),
            );
          },
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final quantity = await _askQuantity(
      title: 'Add to inventory',
      product: selected,
      initial: 1,
      min: 1,
      confirmLabel: 'Add',
      helper: 'How many cylinders do you have in stock?',
    );
    if (quantity == null || !mounted) return;
    final res = await _apiService.post('/vendor/products/add', {
      'product_id': selected['id'],
      'quantity': quantity,
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ApiService.messageFrom(res, fallback: 'Could not add product'))),
    );
    if (res.statusCode == 200) _fetchProducts();
  }

  Future<void> _editStock(dynamic pv) async {
    final product = pv['product'] is Map ? pv['product'] as Map : <String, dynamic>{};
    final quantity = await _askQuantity(
      title: 'Update stock',
      product: product,
      initial: int.tryParse('${pv['quantity']}') ?? 0,
      min: 0,
      confirmLabel: 'Save',
      helper: 'Set to 0 to hide this product from customers.',
    );
    if (quantity == null || !mounted) return;
    final res = await _apiService.post('/vendor/products/${pv['id']}/quantity', {'quantity': quantity});
    if (!mounted) return;
    final message = res.statusCode == 404 || res.statusCode == 405
        ? 'Editing stock is not available on the server yet.'
        : ApiService.messageFrom(res, fallback: 'Could not update stock');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    if (res.statusCode == 200) _fetchProducts();
  }

  Future<int?> _askQuantity({
    required String title,
    required Map product,
    required int initial,
    required int min,
    required String confirmLabel,
    required String helper,
  }) {
    final image = ApiService.productImageUrl(product);
    final company = product['company'] is Map ? product['company']['name']?.toString() : null;
    var quantity = initial < min ? min : initial;
    final controller = TextEditingController(text: '$quantity');

    return showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) {
          void setQty(int value) {
            quantity = value < min ? min : value;
            controller.text = '$quantity';
            controller.selection = TextSelection.collapsed(offset: controller.text.length);
            setLocal(() {});
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: OrionNetworkImage(
                            url: image,
                            fit: BoxFit.contain,
                            placeholderIcon: Icons.propane_tank_outlined,
                            placeholderIconSize: 28,
                            placeholderIconColor: AppColors.primary,
                            memCacheWidth: 160,
                            memCacheHeight: 160,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product['name']?.toString() ?? 'Product',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                              ),
                              if (company != null && company.isNotEmpty)
                                Text(
                                  company,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600),
                                ),
                              if (product['weight'] != null)
                                Text('${product['weight']}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Quantity', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: quantity > min ? () => setQty(quantity - 1) : null,
                        icon: const Icon(Icons.remove),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.surfaceSoft,
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(48, 48),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 88,
                        child: TextField(
                          controller: controller,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: AppColors.surfaceSoft,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onChanged: (value) {
                            final parsed = int.tryParse(value);
                            if (parsed != null) setLocal(() => quantity = parsed < min ? min : parsed);
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filledTonal(
                        onPressed: () => setQty(quantity + 1),
                        icon: const Icon(Icons.add),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primarySoft,
                          foregroundColor: AppColors.primary,
                          minimumSize: const Size(48, 48),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    helper,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted, fontSize: 13, height: 1.35),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(96, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  final parsed = int.tryParse(controller.text);
                  Navigator.pop(context, parsed == null || parsed < min ? quantity : parsed);
                },
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _toggleAvailability(dynamic id, bool currentStatus) async {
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
    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('Product Availability'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addProduct,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add product'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(32),
                  children: const [
                    SizedBox(height: 100),
                    Icon(Icons.inventory_2_outlined, size: 72, color: AppColors.subtle),
                    SizedBox(height: 16),
                    Text(
                      'No products in your inventory yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: AppColors.muted, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Tap Add product to stock a cylinder customers can order.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ],
                )
              : RefreshIndicator(
                  onRefresh: _fetchProducts,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    itemCount: _products.length,
                    itemBuilder: (context, index) => _productCard(_products[index]),
                  ),
                ),
    );
  }

  Widget _productCard(dynamic pv) {
    final product = pv['product'] is Map ? pv['product'] as Map : <String, dynamic>{};
    final isAvailable = pv['availability'] == 1 || pv['availability'] == true;
    final quantity = int.tryParse('${pv['quantity']}') ?? 0;
    final image = ApiService.productImageUrl(product);
    final company = product['company'] is Map ? product['company']['name']?.toString() : null;
    final name = product['name']?.toString() ?? 'Product';
    final weight = product['weight']?.toString();
    final price = product['price'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OrionSurfaceCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: OrionNetworkImage(
                    url: image,
                    fit: BoxFit.contain,
                    placeholderIcon: Icons.propane_tank_outlined,
                    placeholderIconSize: 32,
                    placeholderIconColor: AppColors.primary,
                    memCacheWidth: 200,
                    memCacheHeight: 200,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.inkStrong),
                      ),
                      if (company != null && company.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          company,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (weight != null && weight.isNotEmpty) _chip(Icons.scale_outlined, weight),
                          _chip(
                            Icons.inventory_2_outlined,
                            'Stock $quantity',
                            color: quantity > 0 ? AppColors.primaryDark : AppColors.dangerDark,
                            background: quantity > 0 ? AppColors.primarySoft : const Color(0xFFFFEBEE),
                          ),
                          if (price != null) _chip(Icons.payments_outlined, 'TSH $price'),
                          _chip(
                            isAvailable ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            isAvailable ? 'Visible' : 'Hidden',
                            color: isAvailable ? AppColors.primary : AppColors.muted,
                            background: isAvailable ? AppColors.primarySoft : AppColors.surfaceSoft,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Available to customers', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    value: isAvailable,
                    activeColor: AppColors.primary,
                    onChanged: (_) => _toggleAvailability(pv['id'], isAvailable),
                  ),
                ),
                IconButton(
                  tooltip: 'Edit stock',
                  onPressed: () => _editStock(pv),
                  icon: const Icon(Icons.edit_outlined, color: AppColors.primary),
                ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: () => _remove(pv['id']),
                  icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, {Color? color, Color? background}) {
    final fg = color ?? AppColors.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background ?? AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
        ],
      ),
    );
  }
}
