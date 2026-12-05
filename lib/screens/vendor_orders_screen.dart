import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';
import 'dart:convert';

class VendorOrdersArgs {
  /// 0 requests, 1 active, 2 history.
  final int tab;
  final String? historyStatus;
  final String? highlightRequestId;
  final String? highlightOrderId;
  const VendorOrdersArgs({this.tab = 0, this.historyStatus, this.highlightRequestId, this.highlightOrderId});
}

class VendorOrdersScreen extends StatefulWidget {
  final VendorOrdersArgs args;
  const VendorOrdersScreen({super.key, this.args = const VendorOrdersArgs()});

  @override
  State<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends State<VendorOrdersScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();
  List<dynamic> _requests = [];
  List<dynamic> _activeOrders = [];
  List<dynamic> _history = [];
  bool _historyAvailable = true;
  String _historyStatus = 'Delivered';
  bool _isLoading = true;
  bool _checkedHighlight = false;

  static const _historyFilters = ['Delivered', 'Canceled', 'All'];

  @override
  void initState() {
    super.initState();
    _historyStatus = widget.args.historyStatus ?? 'Delivered';
    _tabController = TabController(length: 3, vsync: this, initialIndex: widget.args.tab.clamp(0, 2));
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _apiService.get('/vendor/orders/pending'),
        _apiService.get('/vendor/orders/active'),
        _apiService.get('/vendor/orders/history${_historyStatus == 'All' ? '' : '?status=$_historyStatus'}'),
      ]);
      if (results[0].statusCode == 200) _requests = jsonDecode(results[0].body)['data'] as List? ?? [];
      if (results[1].statusCode == 200) _activeOrders = jsonDecode(results[1].body)['data'] as List? ?? [];
      _historyAvailable = results[2].statusCode == 200;
      _history = _historyAvailable ? (jsonDecode(results[2].body)['data'] as List? ?? []) : [];
    } catch (e) {
      debugPrint('Error fetching data: $e');
    }
    if (!mounted) return;
    setState(() => _isLoading = false);
    _checkHighlight();
  }

  void _checkHighlight() {
    if (_checkedHighlight) return;
    _checkedHighlight = true;
    final requestId = widget.args.highlightRequestId;
    final orderId = widget.args.highlightOrderId;
    bool found = true;
    if (requestId != null) {
      found = _requests.any((r) => '${r['id']}' == requestId);
    } else if (orderId != null) {
      found = [..._activeOrders, ..._history].any((o) => '${o['id']}' == orderId);
    }
    if (!found) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This order is no longer available. It may have expired or been taken by another vendor.')),
      );
    }
  }

  bool _isHighlighted(dynamic item, {required bool request}) {
    final id = request ? widget.args.highlightRequestId : widget.args.highlightOrderId;
    return id != null && '${item['id']}' == id;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmRequest(int id) async {
      final res = await _apiService.post('/vendor/orders/$id/confirm', {});
    if (!mounted) return;
    _toast(res.statusCode == 200 ? 'Order Confirmed!' : ApiService.messageFrom(res, fallback: 'Could not confirm'));
        _fetchData();
    if (res.statusCode == 200) _tabController.animateTo(1);
  }

  Future<void> _declineRequest(int id) async {
      final res = await _apiService.post('/vendor/orders/$id/decline', {});
    if (!mounted) return;
    _toast(res.statusCode == 200 ? 'Order Declined.' : ApiService.messageFrom(res, fallback: 'Could not decline'));
        _fetchData();
  }

  Future<void> _updateStatus(int id, String status) async {
      final res = await _apiService.post('/vendor/orders/$id/status', {'status': status});
    if (!mounted) return;
    _toast(res.statusCode == 200 ? 'Order status updated to $status' : ApiService.messageFrom(res));
        _fetchData();
      }

  String? _customerPhone(Map order) {
    final phone = order['customer']?['user']?['phone_number']?.toString();
    return (phone == null || phone.isEmpty) ? null : phone;
  }

  ({double lat, double lng})? _customerPoint(Map order) {
    final lat = double.tryParse('${order['user_latitude']}');
    final lng = double.tryParse('${order['user_longitude']}');
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng);
  }

  Future<void> _openMap(({double lat, double lng}) point, {bool directions = false}) async {
    final uri = directions
        ? Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${point.lat},${point.lng}&travelmode=driving')
        : Uri.parse('https://www.google.com/maps/search/?api=1&query=${point.lat},${point.lng}');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      _toast('Could not open maps.');
    }
  }

  Future<void> _call(String phone) async {
    if (!await launchUrl(Uri.parse('tel:$phone')) && mounted) {
      _toast('Could not start a call to $phone');
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('Order Management'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          tabs: [
            Tab(text: 'Requests (${_requests.length})', icon: const Icon(Icons.notifications_active_outlined, size: 18)),
            Tab(text: 'Active (${_activeOrders.length})', icon: const Icon(Icons.local_shipping_outlined, size: 18)),
            const Tab(text: 'History', icon: Icon(Icons.history, size: 18)),
          ],
        ),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : TabBarView(
            controller: _tabController,
            children: [
                _refreshable(_buildRequestsList()),
                _refreshable(_buildActiveOrdersList()),
                _refreshable(_buildHistoryList()),
              ],
            ),
    );
  }

  Widget _refreshable(Widget child) => RefreshIndicator(onRefresh: _fetchData, child: child);

  Widget _empty(String text, IconData icon) {
    return ListView(
      children: [
        const SizedBox(height: 120),
        Icon(icon, size: 64, color: AppColors.subtle.withOpacity(0.5)),
        const SizedBox(height: 12),
        Center(
          child: Text(text, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _card({required bool highlight, required Widget child}) {
    final radius = BorderRadius.circular(20);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: highlight ? AppColors.primaryWash : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: highlight ? AppColors.primary : AppColors.border,
            width: highlight ? 1.5 : 1,
          ),
          boxShadow: AppColors.cardShadow,
        ),
        child: child,
      ),
    );
  }

  Widget _buildRequestsList() {
    if (_requests.isEmpty) return _empty('No pending requests.', Icons.inbox_outlined);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: _requests.length,
      itemBuilder: (context, index) {
        final req = _requests[index] as Map;
        final created = '${req['created_at'] ?? ''}';
        return _card(
          highlight: _isHighlighted(req, request: true),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Row(
                children: [
                  Expanded(
                    child: Text(
                      'Request ${req['tracking_number'] ?? '#${req['id']}'}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.inkStrong),
                    ),
                  ),
                  if (created.length >= 16)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(created.substring(11, 16), style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600, fontSize: 12)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Customer: ${req['user']?['name'] ?? 'Customer'}',
                style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
              ),
              const SizedBox(height: 6),
              const Row(
                   children: [
                  Icon(Icons.lock_outline, size: 16, color: AppColors.subtle),
                  SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Phone and location unlock after you accept',
                      style: TextStyle(color: AppColors.muted, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ..._itemLines(req['cart_items']),
                 const SizedBox(height: 16),
                 Row(
                   children: [
                     Expanded(
                    child: ElevatedButton.icon(
                         onPressed: () => _confirmRequest(req['id']),
                      icon: const Icon(Icons.check_rounded),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      label: const Text('Accept'),
                    ),
                  ),
                  const SizedBox(width: 10),
                     Expanded(
                    child: OutlinedButton.icon(
                         onPressed: () => _declineRequest(req['id']),
                      icon: const Icon(Icons.close_rounded, color: AppColors.danger),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        minimumSize: const Size(0, 46),
                        side: const BorderSide(color: AppColors.danger),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      label: const Text('Decline'),
                       ),
                     ),
                   ],
                 ),
               ],
           ),
        );
      },
    );
  }

  Widget _contactActions(Map order) {
    final phone = _customerPhone(order);
    final point = _customerPoint(order);
    if (phone == null && point == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (phone != null)
            OutlinedButton.icon(
              onPressed: () => _call(phone),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.call_rounded),
              label: Text(phone),
            ),
          if (point != null)
            OutlinedButton.icon(
              onPressed: () => _openMap(point),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.location_on_outlined, color: AppColors.danger),
              label: const Text('View location'),
            ),
          if (point != null)
            OutlinedButton.icon(
              onPressed: () => _openMap(point, directions: true),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.border),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.directions_rounded),
              label: const Text('Directions'),
            ),
        ],
      ),
    );
  }

  Widget _orderCard(Map order, {bool actions = true}) {
    return _card(
      highlight: _isHighlighted(order, request: false),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Row(
                   children: [
              Expanded(
                child: Text(
                  'Order ${order['tracking_number'] ?? '#${order['id']}'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.inkStrong),
                ),
              ),
              _buildStatusChip('${order['status']}'),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Customer: ${order['customer']?['user']?['name'] ?? 'Customer'}',
            style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
          ),
          const SizedBox(height: 4),
          Text('Total: TSh ${order['total_amount']}', style: const TextStyle(color: AppColors.inkStrong, fontWeight: FontWeight.w700)),
          Text(
            'Payment: ${order['payment_method'] ?? 'Cash on Delivery'}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          ..._itemLines(order['items']),
          if (actions) _contactActions(order),
          if (actions && order['status'] == 'Confirmed') ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
                     onPressed: () => _updateStatus(order['id'], 'Dispatched'),
              icon: const Icon(Icons.local_shipping_rounded),
                     style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: AppColors.primary,
                       foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              label: const Text('Dispatch Order'),
            ),
          ],
          if (actions && order['status'] == 'Dispatched') ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
                     onPressed: () => _updateStatus(order['id'], 'Delivered'),
              icon: const Icon(Icons.done_all_rounded),
                     style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: AppColors.primaryDark,
                       foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              label: const Text('Mark Delivered'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActiveOrdersList() {
    if (_activeOrders.isEmpty) return _empty('No active orders.', Icons.local_shipping_outlined);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: _activeOrders.length,
      itemBuilder: (context, index) => _orderCard(_activeOrders[index] as Map),
    );
  }

  Widget _buildHistoryList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _historyFilters
              .map(
                (status) => ChoiceChip(
                  label: Text(status),
                  selected: _historyStatus == status,
                  selectedColor: AppColors.primarySoft,
                  labelStyle: TextStyle(
                    color: _historyStatus == status ? AppColors.primaryDark : AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                  side: BorderSide(color: _historyStatus == status ? AppColors.primary : AppColors.border),
                  onSelected: (_) {
                    setState(() => _historyStatus = status);
                    _fetchData();
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 14),
        if (!_historyAvailable)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: Center(
              child: Text(
                'Order history will appear here after the server update.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.muted),
              ),
            ),
          )
        else if (_history.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 80),
            child: Center(
              child: Text(
                'No ${_historyStatus == 'All' ? '' : '${_historyStatus.toLowerCase()} '}orders yet.',
                style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
              ),
            ),
          )
        else
          ..._history.map((order) => _orderCard(order as Map, actions: false)),
      ],
    );
  }

  List<Widget> _itemLines(dynamic items) {
    if (items is! List || items.isEmpty) return const <Widget>[];
    return items.map<Widget>((item) {
      final product = item['product'];
      final name = product is Map ? product['name'] : 'Item';
      final companyData = product is Map ? product['company'] : null;
      final company = companyData is Map ? companyData['name'] : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.propane_tank_outlined, size: 15, color: AppColors.primary),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${item['quantity']} × $name${company != null ? ' · $company' : ''}',
                style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildStatusChip(String status) {
    Color color = AppColors.muted;
    if (status == 'Confirmed') color = AppColors.primary;
    if (status == 'Dispatched') color = AppColors.accent;
    if (status == 'Delivered') color = AppColors.primaryDark;
    if (status == 'Canceled') color = AppColors.danger;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }
}
