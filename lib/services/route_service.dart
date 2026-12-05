import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;
import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'api_service.dart';

/// Same route quality as the website `OrionRoute`:
/// driving routes with alternatives, shortest recommended, Haversine fallback.
class RouteOption {
  final int index;
  final int distanceMeters;
  final int durationSeconds;
  final List<LatLng> points;
  final bool recommended;
  final bool fastest;

  const RouteOption({
    required this.index,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.points,
    required this.recommended,
    required this.fastest,
  });

  bool get hasRoadPath => points.length > 2;

  String get distanceText {
    final km = distanceMeters / 1000;
    return km < 1 ? '$distanceMeters m' : '${km.toStringAsFixed(1)} km';
  }

  String get durationText {
    final mins = math.max(1, (durationSeconds / 60).round());
    if (mins < 60) return '$mins min';
    return '${mins ~/ 60} h ${mins % 60} min';
  }
}

class RouteResult {
  final bool exact;
  final List<RouteOption> routes;
  const RouteResult({required this.exact, required this.routes});

  RouteOption get recommended =>
      routes.firstWhere((r) => r.recommended, orElse: () => routes.first);

  bool get hasRoadPath => routes.any((r) => r.hasRoadPath);
}

class RouteService {
  static const Color recommendedColor = Color(0xFF1A8C44);
  static const Color alternativeColor = Color(0xFF8A94A3);
  static const Color routeHaloColor = Color(0xFFFFFFFF);

  static const String _mapsKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyDpzl9mUKV8-M1JZWUgfydIq7FT84V0yCY',
  );

  final ApiService _api = ApiService();

  /// Origin is the vendor; destination is the customer delivery pin (same as the website).
  Future<RouteResult> draw(LatLng origin, LatLng destination) async {
    final fromApi = await _fromBackend(origin, destination);
    if (fromApi != null && fromApi.exact && fromApi.hasRoadPath) {
      return fromApi;
    }

    final fromGoogle = await _fromDirectionsApi(origin, destination);
    if (fromGoogle != null && fromGoogle.hasRoadPath) {
      return fromGoogle;
    }

    // Prefer a non-exact backend estimate over a pure straight line if available.
    if (fromApi != null && fromApi.routes.isNotEmpty) return fromApi;
    if (fromGoogle != null && fromGoogle.routes.isNotEmpty) return fromGoogle;
    return _straightFallback(origin, destination);
  }

  Future<RouteResult?> _fromBackend(LatLng origin, LatLng destination) async {
    try {
      final response = await _api.get(
        '/order/route'
        '?origin_lat=${origin.latitude}&origin_lng=${origin.longitude}'
        '&dest_lat=${destination.latitude}&dest_lng=${destination.longitude}',
      );
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map || body['routes'] is! List) return null;
      final routes = _parseRoutes(body['routes'] as List, origin, destination);
      if (routes.isEmpty) return null;
      final hasRoadPath = routes.any((r) => r.hasRoadPath);
      return RouteResult(
        exact: body['exact'] == true && hasRoadPath,
        routes: routes,
      );
    } catch (e) {
      debugPrint('Route backend error: $e');
      return null;
    }
  }

  Future<RouteResult?> _fromDirectionsApi(LatLng origin, LatLng destination) async {
    if (_mapsKey.isEmpty) return null;
    try {
      final uri = Uri.https('maps.googleapis.com', '/maps/api/directions/json', {
        'origin': '${origin.latitude},${origin.longitude}',
        'destination': '${destination.latitude},${destination.longitude}',
        'mode': 'driving',
        'alternatives': 'true',
        'departure_time': 'now',
        'traffic_model': 'best_guess',
        'key': _mapsKey,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      if (body is! Map) return null;
      final status = body['status']?.toString();
      if (status != 'OK' || body['routes'] is! List) {
        debugPrint('Directions API status: $status ${body['error_message'] ?? ''}');
        return null;
      }

      final raw = <Map<String, dynamic>>[];
      final googleRoutes = body['routes'] as List;
      for (var i = 0; i < googleRoutes.length; i++) {
        final route = googleRoutes[i] as Map;
        final legs = route['legs'];
        if (legs is! List || legs.isEmpty) continue;
        final leg = legs.first as Map;
        final duration = (leg['duration_in_traffic'] ?? leg['duration']) as Map?;
        final distance = leg['distance'] as Map?;
        raw.add({
          'index': i,
          'distance_meters': distance?['value'] ?? 0,
          'duration_seconds': duration?['value'] ?? 0,
          'polyline': route['overview_polyline']?['points'] ?? '',
          'recommended': false,
          'fastest': false,
        });
      }
      final routes = _rankAndBuild(raw, origin, destination);
      if (routes.isEmpty) return null;
      return RouteResult(exact: true, routes: routes);
    } catch (e) {
      debugPrint('Directions API error: $e');
      return null;
    }
  }

  List<RouteOption> _parseRoutes(List raw, LatLng origin, LatLng destination) {
    final maps = raw.map((r) => Map<String, dynamic>.from(r as Map)).toList();
    return _rankAndBuild(maps, origin, destination);
  }

  List<RouteOption> _rankAndBuild(List<Map<String, dynamic>> raw, LatLng origin, LatLng destination) {
    if (raw.isEmpty) return [];

    var shortest = 0;
    var fastest = 0;
    for (var i = 0; i < raw.length; i++) {
      final d = int.tryParse('${raw[i]['distance_meters']}') ?? 0;
      final t = int.tryParse('${raw[i]['duration_seconds']}') ?? 0;
      if (d < (int.tryParse('${raw[shortest]['distance_meters']}') ?? 1 << 30)) shortest = i;
      if (t < (int.tryParse('${raw[fastest]['duration_seconds']}') ?? 1 << 30)) fastest = i;
    }

    final hasRecommended = raw.any((r) => r['recommended'] == true);
    final hasFastest = raw.any((r) => r['fastest'] == true);

    return List.generate(raw.length, (i) {
      final item = raw[i];
      final encoded = item['polyline']?.toString() ?? '';
      final decoded = encoded.isEmpty ? <LatLng>[] : decodePolyline(encoded);
      final points = _ensureEndpoints(decoded, origin, destination);
      return RouteOption(
        index: i,
        distanceMeters: int.tryParse('${item['distance_meters']}') ?? 0,
        durationSeconds: int.tryParse('${item['duration_seconds']}') ?? 0,
        points: points,
        recommended: hasRecommended ? item['recommended'] == true : i == shortest,
        fastest: hasFastest
            ? item['fastest'] == true
            : (i == fastest && fastest != shortest),
      );
    });
  }

  /// Keep markers visually connected to the drawn path.
  static List<LatLng> _ensureEndpoints(List<LatLng> points, LatLng origin, LatLng destination) {
    if (points.isEmpty) return [origin, destination];
    final out = List<LatLng>.from(points);
    if (haversineKm(out.first, origin) > 0.04) out.insert(0, origin);
    if (haversineKm(out.last, destination) > 0.04) out.add(destination);
    return out;
  }

  RouteResult _straightFallback(LatLng origin, LatLng destination) {
    final km = haversineKm(origin, destination);
    final mins = (km / 20) * 60 + 5;
    return RouteResult(
      exact: false,
      routes: [
        RouteOption(
          index: 0,
          distanceMeters: (km * 1000).round(),
          durationSeconds: (mins * 60).round(),
          points: [origin, destination],
          recommended: true,
          fastest: false,
        ),
      ],
    );
  }

  static double haversineKm(LatLng a, LatLng b) {
    const earth = 6371.0;
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return earth * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  static double _rad(double deg) => deg * math.pi / 180;

  /// Google encoded polyline decoder (same points the website draws).
  static List<LatLng> decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    try {
      while (index < encoded.length) {
        var shift = 0;
        var result = 0;
        int b;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

        shift = 0;
        result = 0;
        do {
          b = encoded.codeUnitAt(index++) - 63;
          result |= (b & 0x1f) << shift;
          shift += 5;
        } while (b >= 0x20);
        lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

        points.add(LatLng(lat / 1e5, lng / 1e5));
      }
    } catch (e) {
      debugPrint('Polyline decode error: $e');
      return [];
    }
    return points;
  }

  static Set<Polyline> buildPolylines({
    required List<RouteOption> routes,
    required int selectedIndex,
    required bool approximate,
    void Function(int index)? onSelect,
  }) {
    if (routes.isEmpty) return {};

    if (approximate) {
      final points = routes.first.points;
      return {
        Polyline(
          polylineId: const PolylineId('approx_halo'),
          points: points,
          color: routeHaloColor,
          width: 8,
          geodesic: true,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
          zIndex: 1,
        ),
        Polyline(
          polylineId: const PolylineId('approx'),
          points: points,
          color: recommendedColor,
          width: 5,
          geodesic: true,
          patterns: [PatternItem.dash(18), PatternItem.gap(12)],
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
          zIndex: 2,
        ),
      };
    }

    final selected = routes.where((r) => r.index == selectedIndex).toList();
    final others = routes.where((r) => r.index != selectedIndex).toList();
    final ordered = [...others, ...selected]; // selected last = on top visually too

    final out = <Polyline>{};
    for (final route in ordered) {
      final isSelected = route.index == selectedIndex;
      final points = route.points;
      if (points.length < 2) continue;

      if (isSelected) {
        out.add(
          Polyline(
            polylineId: PolylineId('halo_${route.index}'),
            points: points,
            color: routeHaloColor,
            width: 10,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            jointType: JointType.round,
            zIndex: 15,
          ),
        );
      }

      out.add(
        Polyline(
          polylineId: PolylineId('route_${route.index}'),
          points: points,
          color: isSelected ? recommendedColor : alternativeColor,
          width: isSelected ? 7 : 5,
          zIndex: isSelected ? 20 : 10,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
          consumeTapEvents: onSelect != null,
          onTap: onSelect == null ? null : () => onSelect(route.index),
        ),
      );
    }
    return out;
  }
}
