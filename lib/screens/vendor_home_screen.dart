import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/localization_service.dart';

import 'dart:convert';
import '../services/api_service.dart';

class VendorHomeScreen extends StatefulWidget {
  const VendorHomeScreen({super.key});

  @override
  State<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

class _VendorHomeScreenState extends State<VendorHomeScreen> {
  final ApiService _apiService = ApiService();
  int _pendingCount = 0;
  int _activeCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    try {
      final pendingRes = await _apiService.get('/vendor/orders/pending');
      final activeRes = await _apiService.get('/vendor/orders/active');

      if (pendingRes.statusCode == 200) {
        final data = jsonDecode(pendingRes.body);
        setState(() => _pendingCount = (data['requests'] as List).length);
      }
      if (activeRes.statusCode == 200) {
        final data = jsonDecode(activeRes.body);
        setState(() => _activeCount = (data['orders'] as List).length);
      }
    } catch (e) {
      debugPrint('Error fetching stats: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final loc = LocalizationService.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor Dashboard'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authProvider.logout();
              Navigator.of(context).pushReplacementNamed('/login');
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Habari, ${authProvider.user?['name'] ?? 'Vendor'}!',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Manage your gas business efficiently.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            _buildStatGrid(context),
            const SizedBox(height: 32),
            _buildMenuCard(
              context,
              title: 'Order Management',
              subtitle: 'Handle incoming requests & active orders',
              icon: Icons.shopping_bag_outlined,
              onTap: () => Navigator.of(context).pushNamed('/vendor-orders'),
            ),
            const SizedBox(height: 16),
            _buildMenuCard(
              context,
              title: 'Product Availability',
              subtitle: 'Toggle stock for your gas cylinders',
              icon: Icons.inventory_2_outlined,
              onTap: () => Navigator.of(context).pushNamed('/vendor-products'),
            ),
             const SizedBox(height: 16),
            _buildMenuCard(
              context,
              title: 'Business Profile',
              subtitle: 'Update your location and details',
              icon: Icons.business_outlined,
              onTap: () => Navigator.of(context).pushNamed('/profile'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatGrid(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _buildStatItem(context, 'Pending', '$_pendingCount', Colors.orange),
        _buildStatItem(context, 'Active', '$_activeCount', Colors.blue),
        _buildStatItem(context, 'Completed', 'N/A', Colors.green),
        _buildStatItem(context, 'Earnings', 'N/A', Colors.purple),
      ],
    );
  }

  Widget _buildStatItem(BuildContext context, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Theme.of(context).primaryColor),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text(subtitle, style: const TextStyle(color: Colors.grey, fontSize: 13)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}
