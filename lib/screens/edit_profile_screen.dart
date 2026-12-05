import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _businessController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();
  bool _isVendor = false;
  bool _ready = false;
  double? _lat;
  double? _lng;
  bool _detecting = false;
  String? _locationStatus;
  bool _locationOk = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final profile = await auth.fetchProfile();
    final user = profile?['user'] as Map? ?? auth.user;
    final vendor = profile?['vendor'] as Map?;
    _nameController.text = user?['name']?.toString() ?? '';
    _emailController.text = user?['email']?.toString() ?? '';
    _phoneController.text = user?['phone_number']?.toString() ?? '';
    _isVendor = vendor != null || auth.isVendor;
    if (vendor != null) {
      _businessController.text = vendor['business_name']?.toString() ?? '';
      _lat = double.tryParse('${vendor['latitude']}');
      _lng = double.tryParse('${vendor['longitude']}');
      if (_lat == 0 && _lng == 0) {
        _lat = null;
        _lng = null;
      }
      _latController.text = _lat?.toStringAsFixed(7) ?? '';
      _lngController.text = _lng?.toStringAsFixed(7) ?? '';
    }
    if (mounted) setState(() => _ready = true);
  }

  /// Same as the web vendor profile: fresh high-accuracy GPS, low-accuracy retry, no fallback point.
  Future<void> _useCurrentLocation() async {
    setState(() {
      _detecting = true;
      _locationStatus = 'Detecting your location...';
      _locationOk = false;
    });
    final result = await LocationService.current(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _detecting = false;
      _locationOk = result.ok;
      _locationStatus = result.message;
      if (result.ok) {
        _lat = result.lat;
        _lng = result.lng;
        _latController.text = _lat!.toStringAsFixed(7);
        _lngController.text = _lng!.toStringAsFixed(7);
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final data = <String, dynamic>{
      'name': _nameController.text.trim(),
      'email': _emailController.text.trim(),
      'phone_number': _phoneController.text.trim(),
    };
    if (_isVendor) {
      data['business_name'] = _businessController.text.trim();
      if (_lat == null || _lng == null) {
        setState(() {
          _locationOk = false;
          _locationStatus = 'Business location is required. Tap "Get My Current Location".';
        });
        return;
      }
      data['latitude'] = _lat;
      data['longitude'] = _lng;
    }
    if (_newPasswordController.text.isNotEmpty) {
      data['current_password'] = _currentPasswordController.text;
      data['new_password'] = _newPasswordController.text;
    }

    final ok = await auth.updateProfile(data);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Profile updated.' : (auth.error ?? 'Update failed'))),
    );
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AuthProvider>().isLoading;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder()),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                      validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      decoration: const InputDecoration(labelText: 'Phone', border: OutlineInputBorder()),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    if (_isVendor) ...[
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _businessController,
                        decoration: const InputDecoration(labelText: 'Business name', border: OutlineInputBorder()),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 20),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Business Location *', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _latController,
                              readOnly: true,
                              decoration: const InputDecoration(labelText: 'Latitude', border: OutlineInputBorder()),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _lngController,
                              readOnly: true,
                              decoration: const InputDecoration(labelText: 'Longitude', border: OutlineInputBorder()),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _detecting ? null : _useCurrentLocation,
                          icon: _detecting
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location),
                          label: const Text('Get My Current Location'),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _locationStatus ?? 'This will update your permanent business coordinates.',
                          style: TextStyle(
                            fontSize: 13,
                            color: _locationStatus == null || _detecting
                                ? Colors.grey
                                : (_locationOk ? AppColors.primaryDark : AppColors.danger),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Change password', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Leave blank to keep your current password. New passwords need 8+ characters with upper, lower, number, and a symbol.',
                        style: TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _currentPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Current password', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _newPasswordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'New password', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: loading ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          foregroundColor: Colors.white,
                        ),
                        child: loading
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
