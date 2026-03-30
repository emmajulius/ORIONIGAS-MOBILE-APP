import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'dart:convert';

class VendorOrdersScreen extends StatefulWidget {
  const VendorOrdersScreen({super.key});

  @override
  State<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends State<VendorOrdersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();
  List<dynamic> _requests = [];
  List<dynamic> _activeOrders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final reqRes = await _apiService.get('/vendor/orders/pending');
      final activeRes = await _apiService.get('/vendor/orders/active');

      if (reqRes.statusCode == 200 && activeRes.statusCode == 200) {
        setState(() {
          _requests = jsonDecode(reqRes.body)['data'];
          _activeOrders = jsonDecode(activeRes.body)['data'];
        });
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _confirmRequest(int id) async {
    try {
      final res = await _apiService.post('/vendor/orders/$id/confirm', {});
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order Confirmed!')));
        _fetchData();
      }
    } catch (e) {
      debugPrint('Error confirming order: $e');
    }
  }

  Future<void> _declineRequest(int id) async {
    try {
      final res = await _apiService.post('/vendor/orders/$id/decline', {});
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Order Declined.')));
        _fetchData();
      }
    } catch (e) {
      debugPrint('Error declining order: $e');
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    try {
      final res = await _apiService.post('/vendor/orders/$id/status', {'status': status});
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Order status updated to $status')));
        _fetchData();
      }
    } catch (e) {
      debugPrint('Error updating status: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor Orders'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Theme.of(context).colorScheme.secondary,
          tabs: const [
            Tab(text: 'Requests', icon: Icon(Icons.notifications_active_outlined)),
            Tab(text: 'Active', icon: Icon(Icons.local_shipping_outlined)),
          ],
        ),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _tabController,
            children: [
              _buildRequestsList(),
              _buildActiveOrdersList(),
            ],
          ),
      floatingActionButton: FloatingActionButton(
        onPressed: _fetchData,
        child: const Icon(Icons.refresh),
      ),
    );
  }

  Widget _buildRequestsList() {
    if (_requests.isEmpty) return const Center(child: Text('No pending requests.'));
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _requests.length,
      itemBuilder: (context, index) {
        final req = _requests[index];
        return Card(
           margin: const EdgeInsets.only(bottom: 16),
           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Row(
                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                   children: [
                     Text('Request #${req['id']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                     Text(req['created_at'].substring(11, 16), style: const TextStyle(color: Colors.grey)),
                   ],
                 ),
                 const Divider(),
                 const SizedBox(height: 8),
                 Text('Customer: ${req['user']['name']}'),
                 Text('Phone: ${req['user']['phone_number']}'),
                 const SizedBox(height: 16),
                 Row(
                   children: [
                     Expanded(
                       child: ElevatedButton(
                         onPressed: () => _confirmRequest(req['id']),
                         style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                         child: const Text('Accept'),
                       ),
                     ),
                     const SizedBox(width: 8),
                     Expanded(
                       child: OutlinedButton(
                         onPressed: () => _declineRequest(req['id']),
                         child: const Text('Decline', style: TextStyle(color: Colors.red)),
                       ),
                     ),
                   ],
                 ),
               ],
             ),
           ),
        );
      },
    );
  }

  Widget _buildActiveOrdersList() {
    if (_activeOrders.isEmpty) return const Center(child: Text('No active orders.'));
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _activeOrders.length,
      itemBuilder: (context, index) {
        final order = _activeOrders[index];
        return Card(
           margin: const EdgeInsets.only(bottom: 16),
           shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Row(
                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
                   children: [
                     Text('Order #${order['id']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                     _buildStatusChip(order['status']),
                   ],
                 ),
                 const Divider(),
                 const SizedBox(height: 8),
                 Text('Customer: ${order['customer']['user']['name']}'),
                 Text('Total: TSh ${order['total_amount']}'),
                 const SizedBox(height: 16),
                 if (order['status'] == 'Confirmed')
                   ElevatedButton(
                     onPressed: () => _updateStatus(order['id'], 'Dispatched'),
                     style: ElevatedButton.styleFrom(
                       minimumSize: const Size(double.infinity, 45),
                       backgroundColor: Colors.blue,
                       foregroundColor: Colors.white,
                     ),
                     child: const Text('Dispatch Order'),
                   ),
                 if (order['status'] == 'Dispatched')
                   ElevatedButton(
                     onPressed: () => _updateStatus(order['id'], 'Delivered'),
                     style: ElevatedButton.styleFrom(
                       minimumSize: const Size(double.infinity, 45),
                       backgroundColor: Colors.green,
                       foregroundColor: Colors.white,
                     ),
                     child: const Text('Mark Delivered'),
                   ),
               ],
             ),
           ),
        );
      },
    );
  }

  Widget _buildStatusChip(String status) {
    Color color = Colors.grey;
    if (status == 'Confirmed') color = Colors.blue;
    if (status == 'Dispatched') color = Colors.orange;
    if (status == 'Delivered') color = Colors.green;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}
