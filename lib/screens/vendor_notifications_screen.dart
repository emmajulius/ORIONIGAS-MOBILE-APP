import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';
import 'vendor_orders_screen.dart';

class VendorNotificationsScreen extends StatefulWidget {
  const VendorNotificationsScreen({super.key});

  @override
  State<VendorNotificationsScreen> createState() => _VendorNotificationsScreenState();
}

class _VendorNotificationsScreenState extends State<VendorNotificationsScreen> {
  final ApiService _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final response = await _api.get('/notifications');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        _items = (body['data'] as List? ?? []).map((n) => Map<String, dynamic>.from(n as Map)).toList();
      }
    } catch (e) {
      debugPrint('Notifications error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  int get _unread => _items.where((n) => n['read_at'] == null).length;

  String _kind(Map item) => (item['type']?.toString() ?? '').split('\\').last;

  Map _data(Map item) {
    final data = item['data'];
    if (data is Map) return data;
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return decoded;
      } catch (_) {}
    }
    return const {};
  }

  String _title(Map item) {
    switch (_kind(item)) {
      case 'OrderReceived':
        return 'New order request';
      case 'OrderCancelled':
        return 'Order cancelled';
      case 'VendorWelcome':
        return 'Welcome to Orioni Gas';
      default:
        return 'Notification';
    }
  }

  IconData _icon(Map item) {
    switch (_kind(item)) {
      case 'OrderReceived':
        return Icons.shopping_bag_outlined;
      case 'OrderCancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  String _when(String? raw) {
    final at = DateTime.tryParse(raw ?? '')?.toLocal();
    if (at == null) return '';
    final diff = DateTime.now().difference(at);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays < 7) return '${diff.inDays} d ago';
    return '${at.day}/${at.month}/${at.year}';
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['read_at'] != null) return;
    setState(() => item['read_at'] = DateTime.now().toIso8601String());
    try {
      await _api.post('/notifications/read', {'notification_id': item['id'].toString()});
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    final unread = _items.where((n) => n['read_at'] == null).toList();
    for (final item in unread) {
      await _markRead(item);
    }
  }

  Future<void> _open(Map<String, dynamic> item) async {
    await _markRead(item);
    if (!mounted) return;
    final data = _data(item);
    final orderId = data['order_id']?.toString();
    final kind = _kind(item);

    if (kind == 'OrderReceived' && orderId != null) {
      // For this notification `order_id` is the order request (order_vendors) id.
      await Navigator.of(context).pushNamed(
        '/vendor-orders',
        arguments: VendorOrdersArgs(tab: 0, highlightRequestId: orderId),
      );
    } else if (kind == 'OrderCancelled' && orderId != null) {
      await Navigator.of(context).pushNamed(
        '/vendor-orders',
        arguments: VendorOrdersArgs(tab: 2, historyStatus: 'Canceled', highlightOrderId: orderId),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_title(item)),
          content: Text(data['message']?.toString() ?? ''),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return OrionSoftScaffold(
      appBar: AppBar(
        title: Text(_unread > 0 ? 'Notifications ($_unread)' : 'Notifications'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          if (_unread > 0)
            TextButton(
              onPressed: _markAllRead,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _items.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Icon(Icons.notifications_off_outlined, size: 64, color: AppColors.subtle),
                        SizedBox(height: 12),
                        Center(child: Text('No notifications.', style: TextStyle(color: AppColors.muted))),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        final unread = item['read_at'] == null;
                        final data = _data(item);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OrionSurfaceCard(
                            padding: EdgeInsets.zero,
                            color: unread ? AppColors.primarySoft : Colors.white,
                            onTap: () => _open(item),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              leading: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: unread ? Colors.white : AppColors.surfaceSoft,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      _icon(item),
                                      color: unread ? AppColors.primary : AppColors.subtle,
                                    ),
                                  ),
                                  if (unread)
                                    Positioned(
                                      right: -2,
                                      top: -2,
                                      child: Container(
                                        width: 11,
                                        height: 11,
                                        decoration: BoxDecoration(
                                          color: AppColors.danger,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              title: Text(
                                _title(item),
                                style: TextStyle(
                                  fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                                  color: AppColors.inkStrong,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  [
                                    if (data['message'] != null) data['message'].toString(),
                                    _when(item['created_at']?.toString()),
                                  ].where((e) => e.toString().isNotEmpty).join('\n'),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.muted, height: 1.35),
                                ),
                              ),
                              isThreeLine: data['message'] != null,
                              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.subtle),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
