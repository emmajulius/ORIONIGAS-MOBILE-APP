import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/product_provider.dart';
import '../services/api_service.dart';
import '../services/localization_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_drawer.dart';
import '../widgets/orion_network_image.dart';
import '../widgets/orion_ui.dart';
import 'product_details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int? _selectedCategoryId;
  int? _selectedCompanyId;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pp = Provider.of<ProductProvider>(context, listen: false);
      Provider.of<CartProvider>(context, listen: false).fetchCart();
      pp.fetchGasCompanies();
      pp.fetchCategories().then((_) async {
        if (pp.categories.isNotEmpty) {
          setState(() => _selectedCategoryId = pp.categories[0]['id']);
          await _loadProducts();
        } else {
          await _loadProducts();
        }
      });
    });
  }

  Future<void> _loadProducts() async {
    final pp = Provider.of<ProductProvider>(context, listen: false);
    await pp.fetchProducts(
      categoryId: _selectedCategoryId,
      companyId: _selectedCompanyId,
      query: _searchController.text,
    );
    if (!mounted) return;
    await OrionNetworkImage.prefetch(
      context,
      pp.products.map(ApiService.productImageUrl),
    );
  }

  Future<void> _pickLanguage() async {
    final localeProvider = Provider.of<LocaleProvider>(context, listen: false);
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Language'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'sw'), child: const Text('Kiswahili')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, 'en'), child: const Text('English')),
        ],
      ),
    );
    if (selected != null) await localeProvider.setLocale(selected);
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final cartCount = context.watch<CartProvider>().count;
    final loc = LocalizationService.of(context);

    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('ORIONI GAS'),
        actions: [
          IconButton(
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
            onPressed: () => Navigator.of(context).pushNamed('/cart'),
          ),
        ],
      ),
      drawer: OrionDrawer(
        primaryItems: [
          OrionDrawerItem(
            icon: Icons.home_outlined,
            label: 'Home',
            onTap: () => Navigator.of(context).pop(),
          ),
          OrionDrawerItem(
            icon: Icons.history_rounded,
            label: 'Order History',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/order-history');
            },
          ),
          OrionDrawerItem(
            icon: Icons.location_on_outlined,
            label: 'Saved Locations',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/saved-locations');
            },
          ),
          OrionDrawerItem(
            icon: Icons.person_outline_rounded,
            label: 'My Profile',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/profile');
            },
          ),
        ],
        secondaryItems: [
          OrionDrawerItem(
            icon: Icons.notifications_outlined,
            label: 'Notifications',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/vendor-notifications');
            },
          ),
          OrionDrawerItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/settings');
            },
          ),
          OrionDrawerItem(
            icon: Icons.language_rounded,
            label: 'Change Language',
            onTap: () {
              Navigator.of(context).pop();
              _pickLanguage();
            },
          ),
        ],
        logoutItem: OrionDrawerItem(
          icon: Icons.logout_rounded,
          label: 'Logout',
          danger: true,
          onTap: () async {
            await authProvider.logout();
            if (!context.mounted) return;
            Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
          },
        ),
      ),
      body: productProvider.isLoading && productProvider.categories.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        gradient: AppColors.heroGradient,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppColors.softShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Habari, ${authProvider.user?['name'] ?? 'Mtumiaji'}',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  height: 1.15,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            loc.translate('What would you like to order today?'),
                            style: TextStyle(color: Colors.white.withOpacity(0.88), fontSize: 13.5, height: 1.25),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            style: const TextStyle(fontSize: 14.5),
                            decoration: InputDecoration(
                              hintText: 'Search gas, weight, company...',
                              prefixIcon: const Icon(Icons.search_rounded, size: 22),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (_) => _loadProducts(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (productProvider.companies.isNotEmpty) ...[
                    SizedBox(
                      height: 44,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        itemCount: productProvider.companies.length + 1,
                        itemBuilder: (context, index) {
                          final isAll = index == 0;
                          final company = isAll ? null : productProvider.companies[index - 1];
                          final id = isAll ? null : int.tryParse('${company['id']}');
                          final selected = _selectedCompanyId == id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(isAll ? 'All companies' : (company['name']?.toString() ?? '')),
                              selected: selected,
                              onSelected: (_) {
                                setState(() => _selectedCompanyId = id);
                                _loadProducts();
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: OrionSectionHeader(title: loc.translate('categories')),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 132,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: productProvider.categories.length,
                      itemBuilder: (context, index) {
                        final category = productProvider.categories[index];
                        return GestureDetector(
                          onTap: () {
                            setState(() => _selectedCategoryId = category['id']);
                            _loadProducts();
                          },
                          child: _buildCategoryCard(category, _selectedCategoryId == category['id']),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 32),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: OrionSectionHeader(title: loc.translate('featured_products')),
                  ),
                  const SizedBox(height: 12),
                  _buildProductList(productProvider.products),
                   if (!productProvider.isLoading && productProvider.products.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 40),
                      child: Center(
                        child: Text(
                          'No products found in this category.',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    ),
                ],
              ),
            ),
              ),
            ),
    );
  }

  String _formatPrice(dynamic price) {
    final value = num.tryParse('$price') ?? 0;
    final whole = value.round().toString();
    final withCommas = whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    return '$withCommas TSh';
  }

  Widget _buildProductList(List<dynamic> products) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1000 ? 3 : 2;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: products.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisExtent: width >= 1000 ? 292 : 278,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
      ),
      itemBuilder: (context, index) => _buildProductCard(products[index]),
    );
  }

  Widget _buildCategoryCard(dynamic category, bool isSelected) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: 118,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primarySoft : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.border,
          width: isSelected ? 1.6 : 1,
        ),
        boxShadow: isSelected ? AppColors.softShadow : AppColors.cardShadow,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isSelected ? Colors.white : AppColors.primaryWash,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.gas_meter_rounded,
              color: isSelected ? AppColors.primary : AppColors.muted,
              size: 30,
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              category['name'] ?? 'N/A',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.primaryDark : AppColors.ink,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _productGridImage(dynamic product) {
    return OrionNetworkImage(
      url: ApiService.productImageUrl(product),
      fit: BoxFit.contain,
      placeholderIcon: Icons.gas_meter_rounded,
      placeholderIconSize: 56,
      memCacheWidth: 420,
      memCacheHeight: 420,
    );
  }

  Future<void> _quickAddToCart(dynamic product) async {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final loc = LocalizationService.of(context);
    final map = Map<String, dynamic>.from(product as Map);
    await cart.addToCart(map, 1);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product['name'] ?? ''} ${loc.translate('added to cart.')}')),
    );
  }

  Widget _buildProductCard(dynamic product) {
    final company = product['company'] is Map ? product['company']['name']?.toString() : null;
    final weight = product['weight']?.toString();
    final name = product['name']?.toString() ?? 'Gas Product';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => ProductDetailsScreen(product: product)),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.primaryWash,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _productGridImage(product),
                    ),
                  ),
                  if (weight != null && weight.isNotEmpty)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          weight,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatPrice(product['price']),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.inkStrong,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            company ?? 'Orioni Gas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.subtle),
                          ),
                        ),
                        InkWell(
                          onTap: () => _quickAddToCart(product),
                          borderRadius: BorderRadius.circular(16),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.add_shopping_cart_outlined, size: 18, color: AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
