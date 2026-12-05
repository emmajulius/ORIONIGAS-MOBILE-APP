import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/localization_service.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  String _userType = 'Customer';
  bool _isPasswordVisible = false;

  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _businessNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _agentController = TextEditingController();

  double? _shopLat;
  double? _shopLng;
  bool _locating = false;
  String? _locationMessage;
  String? _licensePath;
  List<int>? _licenseBytes;
  String? _licenseName;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _businessNameController.dispose();
    _emailController.dispose();
    _agentController.dispose();
    super.dispose();
  }

  Future<void> _onRoleChanged(String value) async {
    setState(() => _userType = value);
    if (value == 'Vendor') {
      await _detectShopLocation();
    }
  }

  Future<void> _detectShopLocation() async {
    final loc = LocalizationService.of(context);
    setState(() {
      _locating = true;
      _locationMessage = loc.translate('Detecting your shop location...');
      _shopLat = null;
      _shopLng = null;
    });
    final result = await LocationService.current(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (result.ok) {
        _shopLat = result.lat;
        _shopLng = result.lng;
        _locationMessage = loc.translate('Shop location found');
      } else {
        _locationMessage = result.message;
      }
    });
  }

  Future<void> _pickLicense() async {
    final loc = LocalizationService.of(context);
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final file = picked.files.first;
    if (file.size > 2 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.translate('PDF must be 2 MB or smaller.'))),
      );
      return;
    }
    setState(() {
      _licensePath = file.path;
      _licenseBytes = file.bytes;
      _licenseName = file.name;
    });
  }

  void _clearLicense() {
    setState(() {
      _licensePath = null;
      _licenseBytes = null;
      _licenseName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final loc = LocalizationService.of(context);
    final isVendor = _userType == 'Vendor';

    return OrionAuthShell(
      showBack: true,
      brandSize: 64,
      eyebrow: isVendor ? 'BECOME A SUPPLIER' : 'GET STARTED',
      headline: loc.translate(isVendor ? 'Become a supplier' : 'Create account'),
      subtitle: loc.translate(
        isVendor
            ? 'Join our network of premium gas suppliers.'
            : 'Join Orioni Gas in a few steps — customers order, vendors deliver.',
      ),
      form: Form(
                    key: _formKey,
                    child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
              loc.translate('Choose how you will use the app.'),
              style: const TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            _RoleSelector(
              value: _userType,
              onChanged: _onRoleChanged,
              customerLabel: loc.translate('Customer'),
              vendorLabel: loc.translate('Vendor'),
            ),
            const SizedBox(height: 22),
            _sectionHeader(
              1,
              loc.translate('Your details'),
              isVendor ? loc.translate('The person who will manage this account') : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _field(
                    controller: _firstNameController,
                    label: loc.translate('First name'),
                    icon: Icons.badge_outlined,
                    requiredText: loc.translate('Required'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _field(
                    controller: _lastNameController,
                    label: loc.translate('Last name'),
                    icon: Icons.badge_outlined,
                    requiredText: loc.translate('Required'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _field(
                          controller: _phoneController,
              label: loc.translate('Phone number'),
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
              helper: loc.translate('We will send a verification code to this number'),
              requiredText: loc.translate('Required'),
            ),
            const SizedBox(height: 14),
            _field(
              controller: _emailController,
              label: loc.translate('Email address'),
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              requiredText: loc.translate('Required'),
              emailError: loc.translate('Enter a valid email'),
            ),
            if (isVendor) ...[
              const SizedBox(height: 22),
              _sectionHeader(
                2,
                loc.translate('Business details'),
                loc.translate('How customers will see your business'),
              ),
              const SizedBox(height: 14),
              _field(
                controller: _businessNameController,
                label: loc.translate('Business name'),
                icon: Icons.store_outlined,
                requiredText: loc.translate('Required'),
              ),
              const SizedBox(height: 14),
              _field(
                controller: _agentController,
                label: loc.translate('Sales agent name (optional)'),
                icon: Icons.handshake_outlined,
                required: false,
                helper: loc.translate('Name of the agent who referred you, if any'),
              ),
              const SizedBox(height: 14),
              Text(
                loc.translate('Business license (optional)'),
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
              ),
              const SizedBox(height: 8),
              Material(
                color: const Color(0xFFF8FCF9),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  onTap: _pickLicense,
                  borderRadius: BorderRadius.circular(12),
                  child: CustomPaint(
                    painter: _DashedBorderPainter(
                      color: const Color(0xFFCFE5D7),
                      radius: 12,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE8F5EE),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.upload_file_rounded, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _licenseName ?? loc.translate('Click to upload your license'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.inkStrong,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  loc.translate('PDF only, up to 2 MB'),
                                  style: const TextStyle(color: AppColors.muted, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          if (_licenseName != null)
                            IconButton(
                              tooltip: loc.translate('Remove'),
                              onPressed: _clearLicense,
                              icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _sectionHeader(
                3,
                loc.translate('Shop location'),
                loc.translate('Customers within 3 km of your shop will be able to order from you'),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _shopLat != null ? AppColors.primaryWash : const Color(0xFFFFF4ED),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _shopLat != null
                        ? AppColors.primary.withValues(alpha: 0.2)
                        : AppColors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _locating
                          ? Icons.hourglass_top_rounded
                          : (_shopLat != null ? Icons.check_circle_rounded : Icons.warning_amber_rounded),
                      color: _shopLat != null ? AppColors.primary : AppColors.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _shopLat != null
                            ? '${_locationMessage ?? loc.translate('Shop location found')}\nLat: ${_shopLat!.toStringAsFixed(5)}, Lng: ${_shopLng!.toStringAsFixed(5)}'
                            : (_locationMessage ??
                                loc.translate('Allow location access so customers can find your shop')),
                        style: TextStyle(
                          color: _shopLat != null ? AppColors.primaryDark : AppColors.ink,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _locating ? null : _detectShopLocation,
                      child: Text(_locating ? '...' : loc.translate('Try again')),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                loc.translate('Please register while you are at your shop.'),
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 22),
            _sectionHeader(
              isVendor ? 4 : 2,
              loc.translate('Account security'),
              loc.translate('Choose a password to log in with'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: !_isPasswordVisible,
              decoration: InputDecoration(
                labelText: loc.translate('Password'),
                helperText: loc.translate('At least 8 characters'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    _isPasswordVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                ),
              ),
              validator: (value) =>
                  (value == null || value.length < 8) ? loc.translate('Minimum 8 characters') : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmController,
              obscureText: !_isPasswordVisible,
              decoration: InputDecoration(
                labelText: loc.translate('Confirm password'),
                prefixIcon: const Icon(Icons.lock_outline_rounded),
              ),
              validator: (value) =>
                  value != _passwordController.text ? loc.translate('Passwords do not match') : null,
            ),
            const SizedBox(height: 22),
            OrionGradientButton(
              label: loc.translate(isVendor ? 'Become a supplier' : 'Create account'),
              icon: Icons.arrow_forward_rounded,
              loading: authProvider.isLoading,
              onPressed: _submitRegistration,
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(loc.translate('Already have an account? Login')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(int step, String title, String? subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Text(
            '$step',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.inkStrong),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.3)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool required = true,
    String? helper,
    String requiredText = 'Required',
    String emailError = 'Enter a valid email',
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        prefixIcon: Icon(icon),
      ),
      validator: (value) {
        if (!required) return null;
        if (value == null || value.trim().isEmpty) return requiredText;
        if (keyboardType == TextInputType.emailAddress && !value.contains('@')) {
          return emailError;
        }
        return null;
      },
    );
  }

  Future<void> _submitRegistration() async {
    if (!_formKey.currentState!.validate()) return;
    final loc = LocalizationService.of(context);

    double? lat;
    double? lng;
    if (_userType == 'Vendor') {
      if (_shopLat == null || _shopLng == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc.translate('Allow location access so we can set your shop pin.'))),
        );
        await _detectShopLocation();
        if (!mounted || _shopLat == null || _shopLng == null) return;
      }
      lat = _shopLat;
      lng = _shopLng;
    } else {
      final location = await LocationService.currentOrFallback();
      if (!mounted) return;
      lat = location.lat;
      lng = location.lng;
    }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final Map<String, dynamic> data = {
      'phone_number': _phoneController.text.trim(),
      'email': _emailController.text.trim(),
        'password': _passwordController.text,
      'password_confirmation': _confirmController.text,
        'user_type': _userType,
      'firstname': _firstNameController.text.trim(),
      'lastname': _lastNameController.text.trim(),
      'latitude': lat,
      'longitude': lng,
      };

      if (_userType == 'Vendor') {
      data['business_name'] = _businessNameController.text.trim();
      final agent = _agentController.text.trim();
      if (agent.isNotEmpty) data['sales_agent_name'] = agent;
    }

    final step = await authProvider.startRegistration(
      data,
      licensePath: _userType == 'Vendor' ? _licensePath : null,
      licenseBytes: _userType == 'Vendor' ? _licenseBytes : null,
      licenseFilename: _userType == 'Vendor' ? _licenseName : null,
    );
    if (!mounted) return;
    if (step == 'otp') {
      final verified = await _askForOtp();
      if (!mounted) return;
      if (verified) {
        Navigator.of(context).pushReplacementNamed(authProvider.homeRoute);
      }
      return;
    }
    if (step == 'done') {
      Navigator.of(context).pushReplacementNamed(authProvider.homeRoute);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.error ?? 'Registration failed. Please check the details and try again.'),
        ),
      );
    }
  }

  Future<bool> _askForOtp() async {
    final loc = LocalizationService.of(context);
    final code = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(loc.translate('Verify your phone'), style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'We sent a 6-digit code to ${_phoneController.text.trim()}.',
              style: const TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofocus: true,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 6),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                labelText: 'SMS code',
                counterText: '',
                filled: true,
                fillColor: AppColors.surfaceSoft,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(loc.translate('Cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(loc.translate('Continue')),
          ),
        ],
      ),
    );
    if (submit != true || !mounted) return false;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final ok = await authProvider.verifyRegistration(_phoneController.text.trim(), code.text.trim());
    if (!mounted) return false;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(authProvider.error ?? 'Invalid or expired code')),
      );
    }
    return ok;
  }
}

class _RoleSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final String customerLabel;
  final String vendorLabel;

  const _RoleSelector({
    required this.value,
    required this.onChanged,
    required this.customerLabel,
    required this.vendorLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(child: _chip('Customer', customerLabel, Icons.shopping_bag_outlined)),
          Expanded(child: _chip('Vendor', vendorLabel, Icons.local_shipping_outlined)),
        ],
      ),
    );
  }

  Widget _chip(String valueKey, String label, IconData icon) {
    final selected = value == valueKey;
    return Material(
      color: selected ? AppColors.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => onChanged(valueKey),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: selected ? Colors.white : AppColors.muted),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(metric.extractPath(distance, next.clamp(0, metric.length)), paint);
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
