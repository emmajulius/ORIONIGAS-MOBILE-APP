import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import 'dart:convert';
import 'order_tracking_screen.dart';

class VendorSelectionScreen extends StatefulWidget {
  const VendorSelectionScreen({super.key});

  @override
  State<VendorSelectionScreen> createState() => _VendorSelectionScreenState();
}

class _VendorSelectionScreenState extends State<VendorSelectionScreen> {
  GoogleMapController? _mapController;
  final Set<Marker> _markers = {};
  List<dynamic> _vendors = [];
  bool _isLoading = true;
  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _fetchNearbyVendors();
  }

  Future<void> _fetchNearbyVendors() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiService.get('/vendors/nearby');
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _vendors = data['vendors'] ?? [];
          _isLoading = false;
          _updateMarkers();
        });
      }
    } catch (e) {
      debugPrint('Error fetching vendors: $e');
      setState(() => _isLoading = false);
    }
  }

  void _updateMarkers() {
    _markers.clear();
    for (var vendor in _vendors) {
      final lat = double.tryParse(vendor['latitude'].toString());
      final lng = double.tryParse(vendor['longitude'].toString());
      if (lat != null && lng != null) {
        _markers.add(
          Marker(
            markerId: MarkerId(vendor['id'].toString()),
            position: LatLng(lat, lng),
            infoWindow: InfoWindow(
              title: vendor['name'] ?? 'Vendor',
              snippet: 'Distance: ${vendor['distance']} km',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Vendor'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                GoogleMap(
                  onMapCreated: (controller) => _mapController = controller,
                  initialCameraPosition: const CameraPosition(
                    target: LatLng(-6.7924, 39.2083), // Default to Dar es Salaam
                    zoom: 12,
                  ),
                  markers: _markers,
                ),
                DraggableScrollableSheet(
                  initialChildSize: 0.3,
                  minChildSize: 0.1,
                  maxChildSize: 0.6,
                  builder: (context, scrollController) {
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: ListView.builder(
                        controller: scrollController,
                        itemCount: _vendors.length,
                        itemBuilder: (context, index) {
                          final vendor = _vendors[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context).primaryColor,
                              child: const Icon(Icons.store, color: Colors.white),
                            ),
                            title: Text(vendor['name'] ?? 'Unknown Vendor'),
                            subtitle: Text('${vendor['distance']} km away'),
                            trailing: ElevatedButton(
                              onPressed: () {
                                _confirmOrder(vendor);
                              },
                              child: const Text('Select'),
                            ),
                            onTap: () {
                              final lat = double.tryParse(vendor['latitude'].toString());
                              final lng = double.tryParse(vendor['longitude'].toString());
                              if (lat != null && lng != null) {
                                _mapController?.animateCamera(
                                  CameraUpdate.newLatLngZoom(LatLng(lat, lng), 15),
                                );
                              }
                            },
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }

  void _confirmOrder(dynamic vendor) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Order'),
        content: Text('Send your order to ${vendor['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _submitOrder(vendor);
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitOrder(dynamic vendor) async {
    final response = await _apiService.post('/order/send', {
      'vendor_id': vendor['id'],
    });

    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order sent! Waiting for confirmation...')),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => OrderTrackingScreen(vendor: vendor),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to send order. Please try again.')),
      );
    }
  }
}
