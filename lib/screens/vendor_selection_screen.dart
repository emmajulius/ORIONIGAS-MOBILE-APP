import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../services/api_service.dart';
import '../services/localization_service.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_map.dart';
import '../widgets/orion_ui.dart';
import 'order_tracking_screen.dart';
import 'saved_locations_screen.dart';

enum _Stage { locating, confirm, connecting, noVendors, waiting, timeout }

class VendorSelectionScreen extends StatefulWidget {
  const VendorSelectionScreen({super.key});

  @override
  State<VendorSelectionScreen> createState() => _VendorSelectionScreenState();
}

class _VendorSelectionScreenState extends State<VendorSelectionScreen> {
  static const int _searchSeconds = 600;
  static const Color _ringColor = AppColors.primary;

  final ApiService _api = ApiService();
  GoogleMapController? _mapController;
  Timer? _tick;
  Timer? _poll;
  bool _pollInFlight = false;
  BitmapDescriptor? _deliveryIcon;

  _Stage _stage = _Stage.locating;
  String _locationLabel = 'Current location';
  String? _locationNote;
  double _lat = LocationService.fallbackLat;
  double _lng = LocationService.fallbackLng;
  int _secondsLeft = _searchSeconds;
  int _vendorCount = 0;
  String? _noVendorsMessage;
  List<dynamic> _legacyVendors = [];

  @override
  void initState() {
    super.initState();
    _prepareMarker();
    _start();
  }

  Future<void> _prepareMarker() async {
    final icon = await OrionMapMarkers.pin(
      fill: AppColors.primary,
      icon: Icons.home_rounded,
    );
    if (!mounted) return;
    setState(() => _deliveryIcon = icon);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _stage = _Stage.locating);
    final results = await Future.wait([
      _resumeActiveProcess(),
      LocationService.activeLocation(),
    ]);
    if (!mounted || results[0] == true) return;

    final active = results[1] as Map<String, dynamic>?;
    final lat = active == null ? null : LocationService.latOf(active);
    final lng = active == null ? null : LocationService.lngOf(active);
    if (lat != null && lng != null) {
      // Same as the web: a stored location is confirmed before the search starts.
      _setPin(lat, lng, active!['name']?.toString() ?? 'Saved location');
      setState(() => _stage = _Stage.confirm);
      return;
    }

    final gps = await LocationService.current();
    if (!mounted) return;
    if (gps.ok) {
      _setPin(gps.lat!, gps.lng!, 'Current location');
      await _broadcast();
    } else {
      _setPin(LocationService.fallbackLat, LocationService.fallbackLng, 'Choose a delivery location');
      setState(() {
        _locationNote = gps.message;
        _stage = _Stage.confirm;
      });
    }
  }

  void _setPin(double lat, double lng, String label) {
    _lat = lat;
    _lng = lng;
    _locationLabel = label;
    _locationNote = null;
    _mapController?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(lat, lng), 16));
  }

  Future<bool> _resumeActiveProcess() async {
    try {
      final response = await _api.get('/order/active-process');
      if (!mounted || response.statusCode != 200) return false;
      final body = jsonDecode(response.body);
      if (body is! Map) return false;
      if (body['stage'] == 'confirmed' && body['order'] is Map) {
        await _onAccepted(Map<String, dynamic>.from(body['order'] as Map));
        return true;
      }
      if (body['stage'] == 'searching') {
        _lat = double.tryParse('${body['user_latitude']}') ?? _lat;
        _lng = double.tryParse('${body['user_longitude']}') ?? _lng;
        _startCounter(int.tryParse('${body['remaining_seconds']}') ?? _searchSeconds);
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _changeLocation() async {
    final picked = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (_) => const SavedLocationsScreen(selectMode: true)),
    );
    if (picked == null || !mounted) return;
    final lat = LocationService.latOf(picked);
    final lng = LocationService.lngOf(picked);
    if (lat == null || lng == null) return;
    setState(() {
      _setPin(lat, lng, picked['name']?.toString() ?? 'Saved location');
      _stage = _Stage.confirm;
    });
  }

  Future<void> _broadcast() async {
    if (_stage == _Stage.connecting || _stage == _Stage.waiting) return;
    _mapController = null;
    setState(() => _stage = _Stage.connecting);

    try {
      final response = await _api.post('/order/broadcast', {
        'user_latitude': _lat,
        'user_longitude': _lng,
      });
      if (!mounted) return;

      Map? body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) body = decoded;
      } catch (_) {}

      if (response.statusCode == 200 && body != null) {
        _vendorCount = int.tryParse('${body['vendor_count']}') ?? 0;
        _startCounter(_searchSeconds);
        return;
      }
      if (response.statusCode == 404 && body != null && body['success'] == false) {
        _showNoVendors();
        return;
      }
      if (response.statusCode == 404 || response.statusCode == 405) {
        await _broadcastWithLegacyEndpoints();
        return;
      }
      _showNoVendors(ApiService.messageFrom(response, fallback: 'Could not reach vendors. Please try again.'));
    } catch (_) {
      if (mounted) _showNoVendors('Could not reach the server. Check your internet and try again.');
    }
  }

  Future<void> _broadcastWithLegacyEndpoints() async {
    final nearby = await _api.get('/vendors/nearby?latitude=$_lat&longitude=$_lng');
    if (!mounted) return;
    final vendors = nearby.statusCode == 200
        ? ((jsonDecode(nearby.body)['data']?['vendors'] ?? []) as List)
        : const [];
    if (vendors.isEmpty) {
      _showNoVendors();
      return;
    }
    await Future.wait(vendors.map((vendor) => _api.post('/order/send', {
          'vendor_id': vendor['id'],
          'user_latitude': _lat,
          'user_longitude': _lng,
        })));
    if (!mounted) return;
    _legacyVendors = vendors;
    _vendorCount = vendors.length;
    _startCounter(_searchSeconds);
  }

  void _showNoVendors([String? message]) {
    setState(() {
      _noVendorsMessage = message;
      _stage = _Stage.noVendors;
    });
  }

  void _startCounter(int seconds) {
    _tick?.cancel();
    _poll?.cancel();
    setState(() {
      _secondsLeft = seconds.clamp(0, _searchSeconds);
      _stage = _Stage.waiting;
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, _searchSeconds));
      if (_secondsLeft <= 0) {
        timer.cancel();
        _giveUp();
      }
    });
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _checkAccepted());
    _checkAccepted();
  }

  Future<void> _checkAccepted() async {
    if (_pollInFlight || _stage != _Stage.waiting) return;
    _pollInFlight = true;
    try {
      if (_legacyVendors.isNotEmpty) {
        for (final vendor in _legacyVendors) {
          final response = await _api.get('/order/check-confirmation?vendor_id=${vendor['id']}');
          if (!mounted || response.statusCode != 200) continue;
          final body = jsonDecode(response.body);
          final data = body['data'] is Map ? body['data'] as Map : body as Map;
          if (data['confirmed'] == true || data['status'] == 'confirmed') {
            await _onAccepted({
              'vendor_id': vendor['id'],
              'vendor_name': vendor['business_name'],
              'latitude': vendor['latitude'],
              'longitude': vendor['longitude'],
              'distance_km': vendor['distance'],
            });
            return;
          }
        }
        return;
      }
      final response = await _api.get('/order/accepted');
      if (!mounted || response.statusCode != 200) return;
      final accepted = jsonDecode(response.body)['vendors'] as List? ?? [];
      if (accepted.isNotEmpty) {
        await _onAccepted(Map<String, dynamic>.from(accepted.first as Map));
      }
    } catch (e) {
      debugPrint('Accepted poll error: $e');
    } finally {
      _pollInFlight = false;
    }
  }

  Future<void> _onAccepted(Map<String, dynamic> vendor) async {
    _tick?.cancel();
    _poll?.cancel();
    if (!mounted) return;
    await context.read<CartProvider>().clearCart();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OrderTrackingScreen(vendor: {
          'id': vendor['vendor_id'] ?? vendor['id'],
          'business_name': vendor['vendor_name'] ?? vendor['business_name'],
          'latitude': vendor['latitude'],
          'longitude': vendor['longitude'],
          'vendor_phone': vendor['vendor_phone'],
          'distance_km': vendor['distance_km'],
          'estimated_time_mins': vendor['estimated_time_mins'],
          'customer_latitude': vendor['user_latitude'] ?? _lat,
          'customer_longitude': vendor['user_longitude'] ?? _lng,
          'confirmed': true,
        }),
      ),
    );
  }

  Future<void> _giveUp() async {
    _poll?.cancel();
    setState(() => _stage = _Stage.timeout);
    await _api.post('/order/no-vendors', {});
    for (final vendor in _legacyVendors) {
      await _api.post('/order/auto-decline', {'vendor_id': vendor['id']});
    }
  }

  Future<void> _cancel() async {
    _tick?.cancel();
    _poll?.cancel();
    if (mounted) Navigator.of(context).pop();
    await _api.post('/order/cancel-broadcast', {});
    for (final vendor in _legacyVendors) {
      await _api.post('/order/auto-decline', {'vendor_id': vendor['id']});
    }
  }

  void _backToShopping() {
    Navigator.of(context).popUntil((route) => route.isFirst || route.settings.name == '/home');
  }

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService.of(context);
    return PopScope(
      canPop: _stage != _Stage.waiting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _stage == _Stage.waiting) _confirmCancel(loc);
      },
      child: Scaffold(
        backgroundColor: AppColors.surfaceSoft,
        appBar: AppBar(
          title: Text(loc.translate(_stage == _Stage.waiting ? 'Waiting for vendors' : 'Place Order')),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _body(loc),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmCancel(LocalizationService loc) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc.translate('Cancel search?')),
        content: Text(loc.translate('Vendors will stop receiving this order.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(loc.translate('Keep waiting'))),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: Text(loc.translate('Cancel search'))),
        ],
      ),
    );
    if (yes == true) _cancel();
  }

  Widget _body(LocalizationService loc) {
    switch (_stage) {
      case _Stage.locating:
        return _progress(
          loc.translate('Getting your location...'),
          loc.translate('We are identifying your delivery point to find nearby vendors.'),
        );
      case _Stage.connecting:
        return _progress(
          loc.translate('Connecting...'),
          loc.translate('Checking which vendors near you have your products.'),
        );
      case _Stage.confirm:
        return _confirmView(loc);
      case _Stage.noVendors:
        return _messageView(
          icon: Icons.storefront_outlined,
          color: AppColors.accent,
          title: loc.translate('No vendors currently have this product near you.'),
          text: _noVendorsMessage ??
              loc.translate('Only vendors within 3 km who stock every item in your order can receive it. Try another location or check again later.'),
          actions: [
            ElevatedButton.icon(
              onPressed: _changeLocation,
              icon: const Icon(Icons.edit_location_alt_outlined),
              label: Text(loc.translate('Change location')),
            ),
            OutlinedButton.icon(
              onPressed: _broadcast,
              icon: const Icon(Icons.refresh),
              label: Text(loc.translate('Try again')),
            ),
            TextButton(onPressed: _backToShopping, child: Text(loc.translate('Back to shopping'))),
          ],
        );
      case _Stage.timeout:
        return _messageView(
          icon: Icons.timer_off_outlined,
          color: Colors.red,
          title: loc.translate('No Vendors Available'),
          text: loc.translate('We could not find a vendor to accept your order within the time limit.'),
          actions: [
            ElevatedButton.icon(
              onPressed: () {
                setState(() => _stage = _Stage.confirm);
              },
              icon: const Icon(Icons.refresh),
              label: Text(loc.translate('Try again')),
            ),
            TextButton(onPressed: _backToShopping, child: Text(loc.translate('Back to shopping'))),
          ],
        );
      case _Stage.waiting:
        return _counterView(loc);
    }
  }

  Widget _progress(String title, String text) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 5)),
          const SizedBox(height: 24),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 32),
          ...List.generate(3, (_) => const _SkeletonRow()),
        ],
      ),
    );
  }

  Widget _messageView({
    required IconData icon,
    required Color color,
    required String title,
    required String text,
    required List<Widget> actions,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          CircleAvatar(
            radius: 44,
            backgroundColor: color.withOpacity(0.12),
            child: Icon(icon, size: 44, color: color),
          ),
          const SizedBox(height: 24),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, height: 1.4)),
          const SizedBox(height: 32),
          for (final action in actions) Padding(padding: const EdgeInsets.only(bottom: 10), child: action),
        ],
      ),
    );
  }

  Widget _confirmView(LocalizationService loc) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              GoogleMap(
                style: OrionMapStyle.light,
                initialCameraPosition: CameraPosition(target: LatLng(_lat, _lng), zoom: 16),
                markers: {
                  Marker(
                    markerId: const MarkerId('delivery'),
                    position: LatLng(_lat, _lng),
                    icon: _deliveryIcon ??
                        BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                    infoWindow: InfoWindow(title: loc.translate('Delivery point')),
                    draggable: true,
                    onDragEnd: (position) => setState(() {
                      _lat = position.latitude;
                      _lng = position.longitude;
                      _locationLabel = 'Pinned location';
                      _locationNote = null;
                    }),
                  ),
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                compassEnabled: false,
                mapToolbarEnabled: false,
                onMapCreated: (controller) async {
                  _mapController = controller;
                  await controller.animateCamera(CameraUpdate.newLatLngZoom(LatLng(_lat, _lng), 16));
                },
                onTap: (position) => setState(() {
                  _lat = position.latitude;
                  _lng = position.longitude;
                  _locationLabel = 'Pinned location';
                  _locationNote = null;
                }),
              ),
              Positioned(
                right: 14,
                top: 14,
                child: Column(
                  children: [
                    OrionMapFab(
                      icon: Icons.my_location_rounded,
                      tooltip: 'Recenter',
                      onTap: () => _mapController?.animateCamera(
                        CameraUpdate.newLatLngZoom(LatLng(_lat, _lng), 16),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OrionMapFab(
                      icon: Icons.add_rounded,
                      tooltip: 'Zoom in',
                      onTap: () => _mapController?.animateCamera(CameraUpdate.zoomIn()),
                    ),
                    const SizedBox(height: 10),
                    OrionMapFab(
                      icon: Icons.remove_rounded,
                      tooltip: 'Zoom out',
                      onTap: () => _mapController?.animateCamera(CameraUpdate.zoomOut()),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 14,
                right: 70,
                top: 14,
                child: OrionSurfaceCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Text(
                    loc.translate('Tap the map to move the pin.'),
                    style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, -6)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.translate('Your order will be delivered to'),
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.location_on_rounded, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.translate(_locationLabel),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.inkStrong,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _locationNote ??
                              '${_lat.toStringAsFixed(5)}, ${_lng.toStringAsFixed(5)}',
                          style: TextStyle(
                            color: _locationNote != null ? AppColors.danger : AppColors.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OrionGradientButton(
                label: loc.translate('Use this location'),
                icon: Icons.check_circle_outline_rounded,
                onPressed: _broadcast,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _changeLocation,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryDark,
                  side: const BorderSide(color: AppColors.border),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.edit_location_alt_outlined),
                label: Text(loc.translate('Change location')),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _counterView(LocalizationService loc) {
    final minutes = _secondsLeft ~/ 60;
    final seconds = (_secondsLeft % 60).toString().padLeft(2, '0');
    return SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const SizedBox(height: 16),
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _secondsLeft / _searchSeconds,
                  strokeWidth: 10,
                  backgroundColor: _ringColor.withOpacity(0.12),
                  valueColor: const AlwaysStoppedAnimation(_ringColor),
                ),
                Center(
                  child: Text(
                    '$minutes:$seconds',
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: _ringColor),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(loc.translate('Time remaining to accept'), style: const TextStyle(color: Colors.grey)),
          const SizedBox(height: 28),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  loc.translate('Waiting for vendor confirmation...'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_vendorCount > 0)
            Text(
              loc.translate('Request sent to {N} vendors nearby.').replaceAll('{N}', '$_vendorCount'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
          const SizedBox(height: 8),
          Text(
            loc.translate('Payment is cash on delivery.'),
            style: const TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 36),
          OutlinedButton.icon(
            onPressed: () => _confirmCancel(loc),
            icon: const Icon(Icons.close),
            label: Text(loc.translate('Cancel search')),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red, minimumSize: const Size(220, 48)),
          ),
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    final shade = Colors.grey.shade200;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircleAvatar(radius: 20, backgroundColor: shade),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 12, width: double.infinity, color: shade),
                const SizedBox(height: 6),
                Container(height: 10, width: 120, color: shade),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
