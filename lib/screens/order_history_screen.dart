import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';
import 'dart:convert';
import 'package:intl/intl.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final ApiService _apiService = ApiService();
  List<dynamic> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  String _money(dynamic value) {
    final n = num.tryParse('$value') ?? 0;
    return n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  Future<void> _cancel(dynamic id) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel order'),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(labelText: 'Reason'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep order')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel order')),
        ],
      ),
    );
    if (confirmed != true) return;
    final res = await _apiService.post('/orders/$id/cancel', {
      'reason': reasonController.text.trim(),
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ApiService.messageFrom(res, fallback: 'Could not cancel order'))),
    );
    if (res.statusCode == 200) _fetchOrders();
  }

  Future<void> _fetchOrders() async {
    setState(() => _isLoading = true);
    try {
      final res = await _apiService.get('/orders');
      if (res.statusCode == 200) {
        setState(() {
          _orders = jsonDecode(res.body)['data'] ?? [];
        });
      }
    } catch (e) {
      debugPrint('Error fetching orders: $e');
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: _fetchOrders,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _orders.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 120),
                      Center(
                        child: Column(
                          children: [
                            Container(
                              width: 88,
                              height: 88,
                              decoration: const BoxDecoration(
                                color: AppColors.primarySoft,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.receipt_long_outlined, size: 40, color: AppColors.primary),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'No orders yet',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.inkStrong),
                            ),
                            const SizedBox(height: 6),
                            const Text('Your deliveries will show up here.', style: TextStyle(color: AppColors.muted)),
                          ],
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: _orders.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _buildOrderCard(_orders[index]),
                    ),
                  ),
      ),
    );
  }

  Widget _buildOrderCard(dynamic order) {
    final date = DateTime.tryParse('${order['created_at']}') ?? DateTime.now();
    final formattedDate = DateFormat('MMM dd, yyyy · HH:mm').format(date);
    final items = (order['items'] as List?) ?? [];
    final status = '${order['status'] ?? ''}';

    return OrionSurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Order #${order['id']}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.inkStrong),
                ),
              ),
              _buildStatusChip(status),
            ],
          ),
          const SizedBox(height: 6),
          Text(formattedDate, style: const TextStyle(color: AppColors.subtle, fontSize: 12.5)),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primaryWash,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vendor: ${order['vendor']?['business_name'] ?? 'Vendor'}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
                ),
                if (order['tracking_number'] != null) ...[
                  const SizedBox(height: 4),
                  Text('Tracking: ${order['tracking_number']}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ],
                const SizedBox(height: 4),
                Text(
                  'Payment: ${order['payment_method'] ?? 'Cash on Delivery'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...items.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  const Icon(Icons.propane_tank_outlined, size: 16, color: AppColors.subtle),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${item['quantity']} × ${item['product']?['name'] ?? 'Product'}',
                      style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w500),
                    ),
                  ),
                  Text('TSh ${_money(item['price'])}', style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            );
          }),
          const Divider(height: 22),
          Row(
            children: [
              const Text('Total', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted)),
              const Spacer(),
              Text(
                'TSh ${_money(order['total_amount'])}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          if (status == 'Confirmed' || status == 'Pending') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _cancel(order['id']),
                child: const Text('Cancel order', style: TextStyle(color: AppColors.danger)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color = AppColors.muted;
    if (status == 'Confirmed') color = AppColors.primary;
    if (status == 'Dispatched') color = AppColors.accent;
    if (status == 'Delivered') color = AppColors.primaryDark;
    if (status == 'Canceled' || status == 'declined') color = AppColors.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}
