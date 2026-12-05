import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/localization_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_network_image.dart';
import '../widgets/orion_ui.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<CartProvider>(context, listen: false).fetchCart();
    });
  }

  String _money(num value) {
    final whole = value.round().toString();
    return whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = Provider.of<CartProvider>(context);
    final loc = LocalizationService.of(context);
    final items = cartProvider.cartItems;

    return OrionSoftScaffold(
      appBar: AppBar(
        title: Text(loc.translate('My Cart')),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: cartProvider.isLoading && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? _buildEmptyCart(loc)
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        children: [
                          OrionSurfaceCard(
                            padding: const EdgeInsets.all(14),
                            color: AppColors.primarySoft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    loc.translate(
                                      'Everything here is ordered together from one nearby vendor. Tap Place Order when you are ready.',
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      height: 1.4,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...items.map((item) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _buildCartItem(item, loc),
                              )),
                          TextButton.icon(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.add_rounded),
                            label: Text(loc.translate('Add more products')),
                          ),
                        ],
                      ),
                    ),
                    _buildCheckoutSection(cartProvider, loc),
                  ],
                ),
    );
  }

  Widget _buildEmptyCart(LocalizationService loc) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
                boxShadow: AppColors.cardShadow,
              ),
              child: const Icon(Icons.shopping_bag_outlined, size: 44, color: AppColors.primary),
            ),
            const SizedBox(height: 22),
            Text(
              loc.translate('Your cart is empty'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.inkStrong,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('Choose a gas cylinder, then tap Place Order or Add to Cart.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: 220,
              child: OrionGradientButton(
                label: loc.translate('Go Shopping'),
                icon: Icons.storefront_outlined,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartItem(dynamic item, LocalizationService loc) {
    final cartProvider = Provider.of<CartProvider>(context, listen: false);
    final qty = int.tryParse('${item['quantity']}') ?? 1;
    final price = double.tryParse('${item['price']}') ?? 0;
    final image = item['image']?.toString();
    final weight = item['weight']?.toString();
    final lineTotal = price * qty;

    return OrionSurfaceCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: AppColors.primaryWash,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: OrionNetworkImage(
                url: image,
                fit: BoxFit.contain,
                placeholderIcon: Icons.propane_tank_outlined,
                placeholderIconSize: 34,
                placeholderIconColor: AppColors.primary,
                memCacheWidth: 220,
                memCacheHeight: 220,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item['name'] ?? 'Gas Product',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppColors.inkStrong,
                          height: 1.25,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: loc.translate('Remove'),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      onPressed: () => cartProvider.removeItem(item['id']),
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 22),
                    ),
                  ],
                ),
                if (weight != null && weight.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(weight, style: const TextStyle(color: AppColors.subtle, fontSize: 12.5)),
                ],
                const SizedBox(height: 4),
                Text(
                  'TSh ${_money(price)} each',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _qtyControl(
                      icon: Icons.remove_rounded,
                      onTap: () => qty <= 1
                          ? cartProvider.removeItem(item['id'])
                          : cartProvider.updateQuantity(item['id'], qty - 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '$qty',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.inkStrong,
                        ),
                      ),
                    ),
                    _qtyControl(
                      icon: Icons.add_rounded,
                      onTap: () => cartProvider.updateQuantity(item['id'], qty + 1),
                    ),
                    const Spacer(),
                    Text(
                      'TSh ${_money(lineTotal)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _qtyControl({required IconData icon, required VoidCallback onTap}) {
    return Material(
      color: AppColors.primarySoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 18, color: AppColors.primaryDark),
        ),
      ),
    );
  }

  Widget _buildCheckoutSection(CartProvider cartProvider, LocalizationService loc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 18, offset: const Offset(0, -6)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  loc.translate('Total Amount'),
                  style: const TextStyle(fontSize: 15, color: AppColors.muted, fontWeight: FontWeight.w600),
                ),
                Text(
                  'TSh ${_money(cartProvider.total)}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                loc.translate('Payment is cash on delivery.'),
                style: const TextStyle(color: AppColors.subtle, fontSize: 12.5),
              ),
            ),
            const SizedBox(height: 14),
            OrionGradientButton(
              label: loc.translate('Place Order'),
              icon: Icons.local_shipping_outlined,
              onPressed: () => Navigator.of(context).pushNamed('/vendor-selection'),
            ),
          ],
        ),
      ),
    );
  }
}
