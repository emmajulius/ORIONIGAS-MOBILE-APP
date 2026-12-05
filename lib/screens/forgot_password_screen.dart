import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final ApiService _api = ApiService();
  bool _otpSent = false;
  bool _loading = false;
  bool _passwordVisible = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_phoneController.text.trim().isEmpty) {
      _formKey.currentState?.validate();
      return;
    }
    setState(() => _loading = true);
    try {
      final response = await _api.post('/forgot-password', {
        'phone_number': _phoneController.text.trim(),
      });
      final message = ApiService.messageFrom(response);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      if (response.statusCode == 200) {
        setState(() => _otpSent = true);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not reach the server.')),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final response = await _api.post('/reset-password', {
        'phone_number': _phoneController.text.trim(),
        'otp': _otpController.text.trim(),
        'password': _passwordController.text,
        'password_confirmation': _confirmController.text,
      });
      final body = jsonDecode(response.body);
      final message = body is Map && body['message'] is String
          ? body['message'] as String
          : ApiService.messageFrom(response);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      if (response.statusCode == 200) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not reset password.')),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return OrionAuthShell(
      showBack: true,
      brandSize: 64,
      eyebrow: 'ACCOUNT RECOVERY',
      headline: _otpSent ? 'Set a new password' : 'Reset password',
      subtitle: _otpSent
          ? 'Enter the SMS code and choose a strong new password.'
          : 'We will send a 6-digit code to the phone on your account.',
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepRow(current: _otpSent ? 1 : 0),
            const SizedBox(height: 20),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              enabled: !_otpSent || !_loading,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Phone is required' : null,
            ),
            const SizedBox(height: 14),
            if (!_otpSent)
              OrionGradientButton(
                label: 'Send OTP',
                icon: Icons.sms_outlined,
                loading: _loading,
                onPressed: _sendOtp,
              )
            else ...[
              TextFormField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 4),
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  labelText: '6-digit OTP',
                  counterText: '',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
                validator: (value) =>
                    value == null || value.trim().length != 6 ? 'Enter the 6-digit code' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                obscureText: !_passwordVisible,
                decoration: InputDecoration(
                  labelText: 'New password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _passwordVisible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _passwordVisible = !_passwordVisible),
                  ),
                ),
                validator: (value) =>
                    value == null || value.length < 8 ? 'Minimum 8 characters' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _confirmController,
                obscureText: !_passwordVisible,
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (value) =>
                    value != _passwordController.text ? 'Passwords do not match' : null,
              ),
              const SizedBox(height: 18),
              OrionGradientButton(
                label: 'Reset password',
                icon: Icons.check_rounded,
                loading: _loading,
                onPressed: _reset,
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _loading
                    ? null
                    : () {
                        setState(() {
                          _otpSent = false;
                          _otpController.clear();
                          _passwordController.clear();
                          _confirmController.clear();
                        });
                      },
                child: const Text('Use a different phone number'),
              ),
              TextButton(
                onPressed: _loading ? null : _sendOtp,
                child: const Text('Resend code'),
              ),
            ],
            if (!_otpSent) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to login'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  final int current;
  const _StepRow({required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _dot(0, 'Phone'),
        Expanded(
          child: Container(
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 8),
            color: current >= 1 ? AppColors.primary : AppColors.border,
          ),
        ),
        _dot(1, 'New password'),
      ],
    );
  }

  Widget _dot(int index, String label) {
    final active = current >= index;
    return Column(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active ? AppColors.primary : AppColors.surfaceSoft,
            border: Border.all(color: active ? AppColors.primary : AppColors.border, width: 1.5),
          ),
          child: Text(
            '${index + 1}',
            style: TextStyle(
              color: active ? Colors.white : AppColors.muted,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: active ? AppColors.primaryDark : AppColors.subtle,
          ),
        ),
      ],
    );
  }
}
