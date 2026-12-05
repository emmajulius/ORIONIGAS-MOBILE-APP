import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';

class VendorCustomersScreen extends StatefulWidget {
  const VendorCustomersScreen({super.key});

  @override
  State<VendorCustomersScreen> createState() => _VendorCustomersScreenState();
}

class _VendorCustomersScreenState extends State<VendorCustomersScreen> {
  final ApiService _api = ApiService();
  List<dynamic> _customers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final response = await _api.get('/vendor/customers');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        _customers = body['data'] as List? ?? [];
      }
    } catch (e) {
      debugPrint('Customers error: $e');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _customers.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 120),
                        Icon(Icons.people_outline, size: 64, color: AppColors.subtle),
                        SizedBox(height: 12),
                        Center(
                          child: Text(
                            'No customers yet.',
                            style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: _customers.length,
                      itemBuilder: (context, index) {
                        final customer = _customers[index] as Map;
                        final user = customer['user'] as Map? ?? {};
                        final name = user['name']?.toString() ?? 'Customer';
                        final phone = user['phone_number']?.toString() ?? '';
                        final initial = name.isNotEmpty ? name[0].toUpperCase() : 'C';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: OrionSurfaceCard(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppColors.primarySoft,
                                  child: Text(
                                    initial,
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.inkStrong,
                                          fontSize: 15,
                                        ),
                                      ),
                                      if (phone.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(phone, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
