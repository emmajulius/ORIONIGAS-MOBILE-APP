import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';
import 'vendor_orders_screen.dart';

class VendorEarningsScreen extends StatefulWidget {
  const VendorEarningsScreen({super.key});

  @override
  State<VendorEarningsScreen> createState() => _VendorEarningsScreenState();
}

class _VendorEarningsScreenState extends State<VendorEarningsScreen> {
  final ApiService _api = ApiService();
  bool _loading = true;
  bool _available = true;
  num _total = 0;
  int _delivered = 0;
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response = await _api.get('/vendor/earnings');
      _available = response.statusCode == 200;
      if (_available) {
        final data = jsonDecode(response.body)['data'] as Map;
        _total = num.tryParse('${data['total_revenue']}') ?? 0;
        _delivered = int.tryParse('${data['delivered_orders']}') ?? 0;
        _rows = (data['rows'] as List? ?? []).map((r) => Map<String, dynamic>.from(r as Map)).toList();
      }
    } catch (e) {
      debugPrint('Earnings error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  String _money(num value) =>
      value.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

  @override
  Widget build(BuildContext context) {
    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('Earnings'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: AppColors.heroGradient,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: AppColors.softShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total earnings',
                          style: TextStyle(color: Colors.white.withOpacity(0.85), fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'TSh ${_money(_total)}',
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$_delivered delivered orders · cash on delivery',
                          style: TextStyle(color: Colors.white.withOpacity(0.85)),
                        ),
                        const SizedBox(height: 14),
                        TextButton.icon(
                          onPressed: () => Navigator.of(context).pushNamed(
                            '/vendor-orders',
                            arguments: const VendorOrdersArgs(tab: 2, historyStatus: 'Delivered'),
                          ),
                          style: TextButton.styleFrom(foregroundColor: Colors.white),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const Text('See delivered orders'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const OrionSectionHeader(title: 'Sales breakdown'),
                  const SizedBox(height: 10),
                  if (!_available)
                    const OrionSurfaceCard(
                      child: Text(
                        'The earnings breakdown will appear here after the server update.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted),
                      ),
                    )
                  else if (_rows.isEmpty)
                    const OrionSurfaceCard(
                      child: Text(
                        'No delivered sales yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted),
                      ),
                    )
                  else
                    ..._rows.map(
                      (row) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: OrionSurfaceCard(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(Icons.propane_tank_outlined, color: AppColors.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${row['company_name']} · ${row['weight']}',
                                      style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${row['date']} · ${row['quantity']} sold',
                                      style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                'TSh ${_money(num.tryParse('${row['total_revenue']}') ?? 0)}',
                                style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                              ),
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
}
