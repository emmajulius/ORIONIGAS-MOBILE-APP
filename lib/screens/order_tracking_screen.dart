import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import 'dart:convert';
import 'dart:async';

class OrderTrackingScreen extends StatefulWidget {
  final dynamic vendor;
  const OrderTrackingScreen({super.key, required this.vendor});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  String _status = 'Waiting for vendor confirmation...';
  bool _isConfirmed = false;
  Timer? _timer;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _startPollingStatus();
  }

  void _startPollingStatus() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      final response = await _apiService.get('/order/check-confirmation');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['confirmed'] == true) {
          setState(() {
            _status = 'Order confirmed! Vendor is on the way.';
            _isConfirmed = true;
          });
          _timer?.cancel();
        } else if (data['declined'] == true) {
          setState(() => _status = 'Order declined by vendor.');
          _timer?.cancel();
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Order Tracking'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: const CameraPosition(
                target: LatLng(-6.7924, 39.2083),
                zoom: 14,
              ),
              markers: {
                 Marker(
                  markerId: const MarkerId('vendor'),
                  position: LatLng(
                    double.parse(widget.vendor['latitude'].toString()),
                    double.parse(widget.vendor['longitude'].toString()),
                  ),
                  infoWindow: InfoWindow(title: widget.vendor['name']),
                ),
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isConfirmed ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isConfirmed ? Icons.check_circle : Icons.timer,
                          color: _isConfirmed ? Colors.green : Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Order Status',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(_status, style: const TextStyle(color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  if (_isConfirmed)
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pushReplacementNamed('/home'),
                        child: const Text('Back to Home'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
