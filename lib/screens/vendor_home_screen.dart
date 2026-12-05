import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

import 'dart:convert';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_drawer.dart';
import '../widgets/orion_ui.dart';
import 'vendor_orders_screen.dart';

class VendorHomeScreen extends StatefulWidget {
  const VendorHomeScreen({super.key});

  @override
  State<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

class _VendorHomeScreenState extends State<VendorHomeScreen> {
  final ApiService _apiService = ApiService();
  int _pendingCount = 0;
  int _activeCount = 0;
  int _deliveredCount = 0;
  String _earnings = '0';
  bool _loadingStats = true;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    setState(() => _loadingStats = true);
    try {
      final statsRes = await _apiService.get('/vendor/stats');
      if (!mounted || statsRes.statusCode != 200) {
        setState(() => _loadingStats = false);
        return;
      }
      final stats = jsonDecode(statsRes.body)['data'] as Map? ?? {};

      int? pending = int.tryParse('${stats['pending_requests']}');
      int? active = int.tryParse('${stats['active_orders']}');
      if (pending == null || active == null) {
        final lists = await Future.wait([
          _apiService.get('/vendor/orders/pending'),
          _apiService.get('/vendor/orders/active'),
        ]);
        int count(response) {
          if (response.statusCode != 200) return 0;
          final list = jsonDecode(response.body)['data'];
          return list is List ? list.length : 0;
        }
        pending ??= count(lists[0]);
        active ??= count(lists[1]);
      }
      if (!mounted) return;
      final revenue = num.tryParse('${stats['delivered_revenue'] ?? stats['total_revenue'] ?? 0}') ?? 0;
      setState(() {
        _pendingCount = pending!;
        _activeCount = active!;
        _deliveredCount = int.tryParse('${stats['delivered_orders']}') ?? 0;
        _earnings = revenue.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
        _loadingStats = false;
      });
    } catch (e) {
      debugPrint('Error fetching stats: $e');
      if (mounted) setState(() => _loadingStats = false);
    }
  }

  Future<void> _open(String route, {Object? arguments}) async {
    await Navigator.of(context).pushNamed(route, arguments: arguments);
    if (mounted) _fetchStats();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final fullName = authProvider.user?['name']?.toString().trim();
    final greetName = (fullName == null || fullName.isEmpty) ? 'Vendor' : fullName;

    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('ORIONI GAS'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: Badge(
              isLabelVisible: _pendingCount > 0,
              label: Text('$_pendingCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () => _open('/vendor-notifications'),
          ),
        ],
      ),
      drawer: OrionDrawer(
        primaryItems: [
          OrionDrawerItem(
            icon: Icons.dashboard_outlined,
            label: 'Vendor desk',
            onTap: () => Navigator.of(context).pop(),
          ),
          OrionDrawerItem(
            icon: Icons.shopping_bag_outlined,
            label: 'Orders',
            onTap: () {
              Navigator.of(context).pop();
              _open('/vendor-orders');
            },
          ),
          OrionDrawerItem(
            icon: Icons.inventory_2_outlined,
            label: 'Products',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/vendor-products');
            },
          ),
          OrionDrawerItem(
            icon: Icons.payments_outlined,
            label: 'Earnings',
            onTap: () {
              Navigator.of(context).pop();
              _open('/vendor-earnings');
            },
          ),
        ],
        secondaryItems: [
          OrionDrawerItem(
            icon: Icons.people_outline,
            label: 'Customers',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/vendor-customers');
            },
          ),
          OrionDrawerItem(
            icon: Icons.business_outlined,
            label: 'Business profile',
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).pushNamed('/profile');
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
      body: RefreshIndicator(
        onRefresh: _fetchStats,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppColors.softShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'VENDOR DESK',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_loadingStats)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Habari, $greetName',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Track requests, stock, and earnings in one place.',
                    style: TextStyle(color: Colors.white.withOpacity(0.88), height: 1.35),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _heroQuickAction(
                          label: 'Pending',
                          value: '$_pendingCount',
                          onTap: () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 0)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _heroQuickAction(
                          label: 'Active',
                          value: '$_activeCount',
                          onTap: () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 1)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_pendingCount > 0) ...[
              const SizedBox(height: 14),
              OrionSurfaceCard(
                padding: const EdgeInsets.all(14),
                color: const Color(0xFFFFF4ED),
                onTap: () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 0)),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.priority_high_rounded, color: AppColors.accent),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '$_pendingCount new request${_pendingCount == 1 ? '' : 's'} waiting for you',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            OrionSectionHeader(
              title: 'Today at a glance',
              actionLabel: 'Refresh',
              onAction: _fetchStats,
            ),
            const SizedBox(height: 12),
            _buildStatGrid(),
            const SizedBox(height: 26),
            const OrionSectionHeader(title: 'Manage'),
            const SizedBox(height: 12),
            ...[
              (
                title: 'Order Management',
                subtitle: 'Handle requests and active deliveries',
                icon: Icons.shopping_bag_outlined,
                onTap: () => _open('/vendor-orders'),
              ),
              (
                title: 'Product Availability',
                subtitle: 'Stock cylinders and toggle visibility',
                icon: Icons.inventory_2_outlined,
                onTap: () => Navigator.of(context).pushNamed('/vendor-products'),
              ),
              (
                title: 'Customers',
                subtitle: 'People who have ordered from you',
                icon: Icons.people_outline,
                onTap: () => Navigator.of(context).pushNamed('/vendor-customers'),
              ),
              (
                title: 'Earnings',
                subtitle: 'Delivered orders and COD totals',
                icon: Icons.payments_outlined,
                onTap: () => _open('/vendor-earnings'),
              ),
              (
                title: 'Notifications',
                subtitle: 'Incoming order alerts',
                icon: Icons.notifications_outlined,
                onTap: () => _open('/vendor-notifications'),
              ),
              (
                title: 'Business Profile',
                subtitle: 'Update location and details',
                icon: Icons.business_outlined,
                onTap: () => Navigator.of(context).pushNamed('/profile'),
              ),
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OrionSurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: item.onTap,
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.icon, color: AppColors.primary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.inkStrong,
                                fontSize: 15.5,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.subtitle,
                              style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.35),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.subtle),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroQuickAction({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withOpacity(0.14),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(value, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: Colors.white.withOpacity(0.9), size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.28,
      children: [
        _buildStatItem('Pending', '$_pendingCount', AppColors.accent, Icons.notifications_active_outlined,
            () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 0))),
        _buildStatItem('Active', '$_activeCount', AppColors.primary, Icons.local_shipping_outlined,
            () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 1))),
        _buildStatItem('Delivered', '$_deliveredCount', AppColors.primaryDark, Icons.done_all_rounded,
            () => _open('/vendor-orders', arguments: const VendorOrdersArgs(tab: 2, historyStatus: 'Delivered'))),
        _buildStatItem('Earnings', 'TSh $_earnings', AppColors.ink, Icons.account_balance_wallet_outlined,
            () => _open('/vendor-earnings')),
      ],
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    Color color,
    IconData icon,
    VoidCallback onTap,
  ) {
    return OrionSurfaceCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const Spacer(),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.inkStrong),
            ),
          ),
        ],
      ),
    );
  }

}
