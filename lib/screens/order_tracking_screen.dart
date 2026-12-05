import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../services/localization_service.dart';
import '../services/route_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_map.dart';
import '../widgets/orion_ui.dart';

class OrderTrackingScreen extends StatefulWidget {
  final dynamic vendor;
  const OrderTrackingScreen({super.key, required this.vendor});

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  bool _isConfirmed = false;
  String? _endedStatus;
  Timer? _timer;
  final ApiService _apiService = ApiService();
  final RouteService _routeService = RouteService();
  late Map<String, dynamic> _vendor;

  GoogleMapController? _mapController;
  List<RouteOption> _routes = [];
  int _selectedRoute = 0;
  bool _exact = false;
  bool _loadingRoute = false;
  String? _distanceText;
  String? _durationText;
  BitmapDescriptor? _customerIcon;
  BitmapDescriptor? _vendorIcon;

  @override
  void initState() {
    super.initState();
    _vendor = Map<String, dynamic>.from(widget.vendor as Map);
    _prepareMarkers();
    if (_vendor['confirmed'] == true) {
      _isConfirmed = true;
      _bootstrapConfirmed();
    } else {
      _startPollingStatus();
    }
  }

  Future<void> _prepareMarkers() async {
    final customer = await OrionMapMarkers.pin(
      fill: AppColors.primary,
      icon: Icons.home_rounded,
    );
    final vendor = await OrionMapMarkers.pin(
      fill: AppColors.accent,
      icon: Icons.local_shipping_rounded,
    );
    if (!mounted) return;
    setState(() {
      _customerIcon = customer;
      _vendorIcon = vendor;
    });
  }

  Future<void> _bootstrapConfirmed() async {
    await _loadDetails();
    if (!mounted) return;
    await _loadRoute();
  }

  Future<void> _loadDetails() async {
    try {
      final response = await _apiService.get('/order/accepted');
      if (!mounted || response.statusCode != 200) return;
      final vendors = jsonDecode(response.body)['vendors'] as List? ?? [];
      final match = vendors.cast<Map>().where((v) => '${v['vendor_id']}' == '${_vendor['id']}');
      if (match.isEmpty) return;
      final order = match.first;
      setState(() {
        for (final key in [
          'vendor_phone',
          'distance_km',
          'estimated_time_mins',
          'latitude',
          'longitude',
          'user_latitude',
          'user_longitude',
        ]) {
          _vendor[key] ??= order[key];
        }
        _vendor['customer_latitude'] ??= order['user_latitude'];
        _vendor['customer_longitude'] ??= order['user_longitude'];
      });
    } catch (e) {
      debugPrint('Tracking details error: $e');
    }
  }

  void _startPollingStatus() {
    _timer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final response = await _apiService.get('/order/check-confirmation?vendor_id=${_vendor['id']}');
        if (!mounted || response.statusCode != 200) return;
        final body = jsonDecode(response.body);
        final data = body['data'] is Map ? body['data'] as Map : body as Map;
        final status = data['status']?.toString();
        if (data['confirmed'] == true || status == 'confirmed') {
          setState(() => _isConfirmed = true);
          _timer?.cancel();
          await _bootstrapConfirmed();
        } else if (status == 'declined' || status == 'expired' || status == 'cancelled') {
          setState(() => _endedStatus = status);
          _timer?.cancel();
        }
      } catch (e) {
        debugPrint('Tracking poll error: $e');
      }
    });
  }

  LatLng? _point(String latKey, String lngKey) {
    final lat = double.tryParse('${_vendor[latKey]}');
    final lng = double.tryParse('${_vendor[lngKey]}');
    if (lat == null || lng == null) return null;
    return LatLng(lat, lng);
  }

  LatLng? get _vendorPoint => _point('latitude', 'longitude');
  LatLng? get _customerPoint =>
      _point('customer_latitude', 'customer_longitude') ?? _point('user_latitude', 'user_longitude');

  Future<void> _loadRoute() async {
    final vendor = _vendorPoint;
    final customer = _customerPoint;
    if (vendor == null || customer == null) return;

    final approxKm = RouteService.haversineKm(vendor, customer);
    final approxMins = (approxKm / 20) * 60 + 5;
    setState(() {
      _loadingRoute = true;
      _exact = false;
      _routes = [
        RouteOption(
          index: 0,
          distanceMeters: (approxKm * 1000).round(),
          durationSeconds: (approxMins * 60).round(),
          points: [vendor, customer],
          recommended: true,
          fastest: false,
        ),
      ];
      _selectedRoute = 0;
      _distanceText = _routes.first.distanceText;
      _durationText = _routes.first.durationText;
    });
    await OrionMapCamera.fit(_mapController, [vendor, customer]);

    final result = await _routeService.draw(vendor, customer);
    if (!mounted) return;

    final selected = result.recommended;
    setState(() {
      _loadingRoute = false;
      _exact = result.exact;
      _routes = result.routes;
      _selectedRoute = selected.index;
      _distanceText = selected.distanceText;
      _durationText = selected.durationText;
    });
    await OrionMapCamera.fit(_mapController, selected.points);
  }

  void _selectRoute(int index) {
    if (index < 0 || index >= _routes.length) return;
    final route = _routes[index];
    setState(() {
      _selectedRoute = index;
      _distanceText = route.distanceText;
      _durationText = route.durationText;
    });
    OrionMapCamera.fit(_mapController, route.points);
  }

  String? get _phone {
    final phone = _vendor['vendor_phone']?.toString();
    if (phone == null || phone.isEmpty || phone == 'N/A') return null;
    return phone;
  }

  Future<void> _call() async {
    final phone = _phone;
    if (phone != null) await launchUrl(Uri.parse('tel:$phone'));
  }

  Future<void> _directions(LatLng vendor) async {
    final customer = _customerPoint;
    final origin = customer == null ? '' : '&origin=${customer.latitude},${customer.longitude}';
    await launchUrl(
      Uri.parse('https://www.google.com/maps/dir/?api=1$origin&destination=${vendor.latitude},${vendor.longitude}'),
      mode: LaunchMode.externalApplication,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService.of(context);
    final vendorPoint = _vendorPoint;
    final customerPoint = _customerPoint;
    final name = _vendor['business_name']?.toString() ?? loc.translate('The vendor');

    final String title;
    final String subtitle;
    if (_endedStatus != null) {
      title = loc.translate('Order $_endedStatus');
      subtitle = loc.translate('Please try again with another location or later.');
    } else if (_isConfirmed) {
      title = '$name ${loc.translate('Accepted Your Order!')}';
      subtitle = loc.translate('The vendor is being dispatched to your location.');
    } else {
      title = loc.translate('Waiting for vendor confirmation...');
      subtitle = name;
    }

    final polylines = RouteService.buildPolylines(
      routes: _routes,
      selectedIndex: _selectedRoute,
      approximate: !_exact,
      onSelect: _selectRoute,
    );

    return Scaffold(
      backgroundColor: AppColors.surfaceSoft,
      appBar: AppBar(
        title: Text(loc.translate('Order Tracking')),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        actions: [
          if (_isConfirmed)
            IconButton(
              tooltip: 'Refresh route',
              onPressed: _loadingRoute ? null : _loadRoute,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                GoogleMap(
                  style: OrionMapStyle.light,
                  initialCameraPosition: CameraPosition(
                    target: customerPoint ?? vendorPoint ?? const LatLng(-6.7924, 39.2083),
                    zoom: 14,
                  ),
                  markers: {
                    if (customerPoint != null)
                      Marker(
                        markerId: const MarkerId('customer'),
                        position: customerPoint,
                        icon: _customerIcon ??
                            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                        infoWindow: InfoWindow(title: loc.translate('Delivery point')),
                        zIndex: 2,
                      ),
                    if (vendorPoint != null)
                      Marker(
                        markerId: const MarkerId('vendor'),
                        position: vendorPoint,
                        icon: _vendorIcon ??
                            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                        infoWindow: InfoWindow(title: name),
                        zIndex: 3,
                      ),
                  },
                  polylines: polylines,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  compassEnabled: false,
                  mapToolbarEnabled: false,
                  buildingsEnabled: true,
                  trafficEnabled: false,
                  onMapCreated: (controller) async {
                    _mapController = controller;
                    if (_routes.isNotEmpty) {
                      await OrionMapCamera.fit(controller, _routes[_selectedRoute].points);
                    } else if (customerPoint != null && vendorPoint != null) {
                      await OrionMapCamera.fit(controller, [customerPoint, vendorPoint]);
                    }
                  },
                ),
                Positioned(
                  right: 14,
                  top: 14,
                  child: Column(
                    children: [
                      OrionMapFab(
                        icon: Icons.fit_screen_rounded,
                        tooltip: 'Fit route',
                        onTap: () {
                          final pts = _routes.isNotEmpty
                              ? _routes[_selectedRoute].points
                              : [
                                  if (customerPoint != null) customerPoint,
                                  if (vendorPoint != null) vendorPoint,
                                ];
                          OrionMapCamera.fit(_mapController, pts);
                        },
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
                if (_loadingRoute)
                  Positioned(
                    top: 14,
                    left: 14,
                    right: 70,
                    child: OrionSurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.primary),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              loc.translate('Finding best route...'),
                              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.inkStrong),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_isConfirmed && _distanceText != null && !_loadingRoute)
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: OrionSurfaceCard(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _exact ? AppColors.primary : AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$_distanceText · $_durationText',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.inkStrong),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _exact ? 'Exact' : 'Approx',
                            style: TextStyle(
                              color: _exact ? AppColors.primaryDark : AppColors.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_isConfirmed && _routes.length > 1)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    loc.translate('Several routes found. Tap a route to view it on the map.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  const SizedBox(height: 8),
                  ..._routes.map((route) {
                    final selected = route.index == _selectedRoute;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: selected ? AppColors.primaryWash : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: () => _selectRoute(route.index),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? AppColors.primary : AppColors.border,
                                width: selected ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 26,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: selected ? AppColors.primary : RouteService.alternativeColor,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '${loc.translate('Route')} ${route.index + 1}',
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                                      ),
                                      if (route.recommended)
                                        _badge(
                                          '${loc.translate('Recommended')} · ${loc.translate('Shortest')}',
                                          AppColors.primary,
                                          Colors.white,
                                        ),
                                      if (route.fastest)
                                        _badge(
                                          loc.translate('Fastest'),
                                          AppColors.primarySoft,
                                          AppColors.primaryDark,
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${route.distanceText} · ${route.durationText}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, -6)),
              ],
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: (_isConfirmed ? AppColors.primary : AppColors.accent).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          _isConfirmed ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
                          color: _isConfirmed ? AppColors.primary : AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16.5,
                                color: AppColors.inkStrong,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(subtitle, style: const TextStyle(color: AppColors.muted, height: 1.35)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_isConfirmed && (_phone != null || vendorPoint != null)) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        if (_phone != null)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _call,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryDark,
                                side: const BorderSide(color: AppColors.border),
                                minimumSize: const Size(0, 46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.call_rounded),
                              label: Text(loc.translate('Call vendor')),
                            ),
                          ),
                        if (_phone != null && vendorPoint != null) const SizedBox(width: 10),
                        if (vendorPoint != null)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _directions(vendorPoint),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryDark,
                                side: const BorderSide(color: AppColors.border),
                                minimumSize: const Size(0, 46),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.directions_rounded),
                              label: Text(loc.translate('Directions')),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_isConfirmed || _endedStatus != null)
                    OrionGradientButton(
                      label: loc.translate('Close'),
                      onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
