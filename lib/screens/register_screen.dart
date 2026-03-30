import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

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
  
  // Vendor specific
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _regionController = TextEditingController();
  final _districtController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    return Scaffold(
      body: Container(
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).primaryColor,
              Theme.of(context).primaryColor.withOpacity(0.8),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Card(
                elevation: 12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Create Account',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).primaryColor,
                              ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Join ORIONI-GAS today',
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 32),
                        
                        DropdownButtonFormField<String>(
                          value: _userType,
                          decoration: InputDecoration(
                            labelText: 'I am a...',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Customer', child: Text('Customer')),
                            DropdownMenuItem(value: 'Vendor', child: Text('Vendor')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              setState(() => _userType = val);
                            }
                          },
                        ),
                        const SizedBox(height: 20),
                        
                        _buildTextField(
                          controller: _phoneController,
                          label: 'Phone Number',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 20),
                        
                        TextFormField(
                          controller: _passwordController,
                          obscureText: !_isPasswordVisible,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outlined),
                            suffixIcon: IconButton(
                              icon: Icon(_isPasswordVisible ? Icons.visibility : Icons.visibility_off),
                              onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                            ),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          validator: (value) => (value == null || value.length < 8) ? 'Minimum 8 characters' : null,
                        ),
                        const SizedBox(height: 20),

                        if (_userType == 'Vendor') ...[
                          _buildTextField(controller: _firstNameController, label: 'First Name', icon: Icons.person),
                          const SizedBox(height: 20),
                          _buildTextField(controller: _lastNameController, label: 'Last Name', icon: Icons.person),
                          const SizedBox(height: 20),
                          _buildTextField(controller: _emailController, label: 'Email Address', icon: Icons.email, keyboardType: TextInputType.emailAddress),
                          const SizedBox(height: 20),
                          _buildTextField(controller: _addressController, label: 'Business Address', icon: Icons.location_on),
                          const SizedBox(height: 20),
                          _buildTextField(controller: _regionController, label: 'Region', icon: Icons.map),
                          const SizedBox(height: 20),
                          _buildTextField(controller: _districtController, label: 'District', icon: Icons.location_city),
                          const SizedBox(height: 20),
                        ],

                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: authProvider.isLoading
                                ? null
                                : _submitRegistration,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: authProvider.isLoading
                                ? const CircularProgressIndicator(color: Colors.white)
                                : const Text('Register', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            "Already have an account? Login",
                            style: TextStyle(color: Theme.of(context).primaryColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
    );
  }

  Future<void> _submitRegistration() async {
    if (_formKey.currentState!.validate()) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      
      final Map<String, dynamic> data = {
        'phone_number': _phoneController.text,
        'password': _passwordController.text,
        'user_type': _userType,
        'latitude': -6.7924, // Hardcoded Dar es Salaam for initial setup
        'longitude': 39.2083,
      };

      if (_userType == 'Vendor') {
        data['firstname'] = _firstNameController.text;
        data['lastname'] = _lastNameController.text;
        data['email'] = _emailController.text;
        data['address'] = _addressController.text;
        data['region'] = _regionController.text;
        data['district'] = _districtController.text;
      }

      final success = await authProvider.register(data);
      if (success) {
        if (_userType == 'Vendor') {
           Navigator.of(context).pushReplacementNamed('/vendor-home');
        } else {
           Navigator.of(context).pushReplacementNamed('/home');
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration failed. Please check the details and try again.')),
        );
      }
    }
  }
}
