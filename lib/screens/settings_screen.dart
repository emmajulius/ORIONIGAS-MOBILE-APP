import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _defaultEmail = 'info@orionigas.com';

  String _email = _defaultEmail;
  String? _phone;
  String? _whatsapp;

  @override
  void initState() {
    super.initState();
    _loadSupport();
  }

  Future<void> _loadSupport() async {
    try {
      final response = await ApiService().get('/app-config');
      if (response.statusCode != 200 || !mounted) return;
      final support = jsonDecode(response.body)['support'];
      if (support is! Map) return;
      String? clean(dynamic value) {
        final text = value?.toString().trim();
        return (text == null || text.isEmpty) ? null : text;
      }
      setState(() {
        _email = clean(support['email']) ?? _defaultEmail;
        _phone = clean(support['phone']);
        _whatsapp = clean(support['whatsapp']);
      });
    } catch (_) {}
  }

  Future<void> _launch(Uri uri, {bool external = false}) async {
    final opened = await launchUrl(uri, mode: external ? LaunchMode.externalApplication : LaunchMode.platformDefault);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open that.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      ('Payment methods', '/Settings/Payment-Methods', Icons.payments_outlined),
      ('About', '/Settings/About', Icons.info_outline),
      ('Privacy policy', '/Settings/Privacy-Policy', Icons.privacy_tip_outlined),
      ('Terms & conditions', '/Settings/Terms-Conditions', Icons.description_outlined),
    ];

    return OrionSoftScaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const OrionSectionHeader(title: 'Help & support'),
          const SizedBox(height: 10),
          OrionSurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _supportTile(
                  Icons.email_outlined,
                  'Email us',
                  _email,
                  () => _launch(Uri(scheme: 'mailto', path: _email, query: 'subject=Orioni Gas support')),
                ),
                if (_phone != null)
                  _supportTile(
                    Icons.call_outlined,
                    'Call us',
                    _phone!,
                    () => _launch(Uri(scheme: 'tel', path: _phone)),
                  ),
                if (_whatsapp != null)
                  _supportTile(
                    Icons.chat_outlined,
                    'WhatsApp',
                    _whatsapp!,
                    () => _launch(
                      Uri.parse('https://wa.me/${_whatsapp!.replaceAll(RegExp(r'[^0-9]'), '')}'),
                      external: true,
                    ),
                    showDivider: false,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const OrionSectionHeader(title: 'From Orioni Gas'),
          const SizedBox(height: 10),
          OrionSurfaceCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < pages.length; i++)
                  _supportTile(
                    pages[i].$3,
                    pages[i].$1,
                    'Open on website',
                    () => _launch(Uri.parse(ApiService.pageUrl(pages[i].$2)), external: true),
                    trailing: Icons.open_in_new_rounded,
                    showDivider: i != pages.length - 1,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _supportTile(
    IconData icon,
    String title,
    String subtitle,
    VoidCallback onTap, {
    IconData trailing = Icons.chevron_right_rounded,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong)),
          subtitle: Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          trailing: Icon(trailing, color: AppColors.subtle, size: 20),
        ),
        if (showDivider) const Divider(height: 1, indent: 70),
      ],
    );
  }
}
