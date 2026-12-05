import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

enum LocationStatus { ok, disabled, denied, failed }

class LocationResult {
  final LocationStatus status;
  final double? lat;
  final double? lng;
  const LocationResult(this.status, {this.lat, this.lng});

  bool get ok => status == LocationStatus.ok;

  String get message {
    switch (status) {
      case LocationStatus.ok:
        return 'Location detected successfully!';
      case LocationStatus.disabled:
        return 'Location is turned off. Turn on location services and try again.';
      case LocationStatus.denied:
        return 'Location permission was denied. Allow location access in settings and try again.';
      case LocationStatus.failed:
        return 'Unable to detect location. Please try again.';
    }
  }
}

class LocationService {
  static const double fallbackLat = -6.7924;
  static const double fallbackLng = 39.2083;
  static const _lastKey = 'last_position';
  static const _activeKey = 'active_location';
  static const _deviceKey = 'saved_locations';
  static const _cacheKey = 'saved_locations_cache';
  static const _freshFor = Duration(minutes: 2);

  static final ApiService _api = ApiService();

  /// Same strategy as the web `OrionLocation.getCurrent`: high accuracy first,
  /// then a low-accuracy retry unless permission was denied.
  static Future<LocationResult> current({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = await _lastPosition(maxAge: _freshFor);
      if (cached != null) return cached;
    }
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(LocationStatus.disabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return const LocationResult(LocationStatus.denied);
      }
    } catch (_) {
      return const LocationResult(LocationStatus.failed);
    }

    for (final accuracy in [LocationAccuracy.high, LocationAccuracy.low]) {
      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: accuracy,
            timeLimit: Duration(seconds: accuracy == LocationAccuracy.high ? 20 : 10),
          ),
        );
        await _remember(position.latitude, position.longitude);
        return LocationResult(LocationStatus.ok, lat: position.latitude, lng: position.longitude);
      } catch (_) {}
    }
    return await _lastPosition() ?? const LocationResult(LocationStatus.failed);
  }

  static Future<({double lat, double lng})> currentOrFallback() async {
    final result = await current();
    if (result.ok) return (lat: result.lat!, lng: result.lng!);
    return (lat: fallbackLat, lng: fallbackLng);
  }

  static Future<void> _remember(double lat, double lng) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastKey, jsonEncode({
      'latitude': lat,
      'longitude': lng,
      'at': DateTime.now().millisecondsSinceEpoch,
    }));
  }

  static Future<LocationResult?> _lastPosition({Duration? maxAge}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastKey);
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map;
    final at = DateTime.fromMillisecondsSinceEpoch((data['at'] as num).toInt());
    if (maxAge != null && DateTime.now().difference(at) > maxAge) return null;
    return LocationResult(
      LocationStatus.ok,
      lat: (data['latitude'] as num).toDouble(),
      lng: (data['longitude'] as num).toDouble(),
    );
  }

  // Saved locations. Synced with the account through /locations; servers that do not
  // have that endpoint yet keep them on this device.

  static Future<List<Map<String, dynamic>>> savedLocations() async {
    try {
      final response = await _api.get('/locations');
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        final list = (body['data'] as List? ?? [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, jsonEncode(list));
        return list;
      }
      if (response.statusCode != 404 && response.statusCode != 405) {
        return _cached();
      }
    } catch (_) {
      return _cached();
    }
    return _deviceLocations();
  }

  static Future<List<Map<String, dynamic>>> _cached() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return _deviceLocations();
    return (jsonDecode(raw) as List).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static Future<List<Map<String, dynamic>>> _deviceLocations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_deviceKey);
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    var changed = false;
    final list = decoded.map((item) {
      final location = Map<String, dynamic>.from(item as Map);
      if (location['id'] == null) {
        location['id'] = 'device_${DateTime.now().microsecondsSinceEpoch}_${location.hashCode}';
        changed = true;
      }
      return location;
    }).toList();
    if (changed) await prefs.setString(_deviceKey, jsonEncode(list));
    return list;
  }

  static Future<void> _saveDevice(List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceKey, jsonEncode(list));
  }

  static bool _isDevice(Map location) => '${location['id']}'.startsWith('device_');

  /// Returns null on success, otherwise an error message.
  static Future<String?> saveLocation(String name, double lat, double lng) async {
    final label = name.trim().isEmpty ? 'My Location' : name.trim();
    try {
      final response = await _api.post('/locations', {'name': label, 'latitude': lat, 'longitude': lng});
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        if (body['location'] is Map) {
          await setActive(Map<String, dynamic>.from(body['location'] as Map));
        }
        return null;
      }
      if (response.statusCode != 404 && response.statusCode != 405) {
        return ApiService.messageFrom(response, fallback: 'Could not save location');
      }
    } catch (_) {}

    final list = await _deviceLocations();
    final duplicate = list.where((l) => l['latitude'] == lat && l['longitude'] == lng);
    if (duplicate.isNotEmpty) {
      return 'You have already saved a location at these exact coordinates as "${duplicate.first['name']}".';
    }
    final location = {
      'id': 'device_${DateTime.now().microsecondsSinceEpoch}',
      'name': label,
      'latitude': lat,
      'longitude': lng,
    };
    list.insert(0, location);
    await _saveDevice(list);
    await setActive(location);
    return null;
  }

  static Future<String?> updateLocation(Map<String, dynamic> location, {String? name, double? lat, double? lng}) async {
    final changes = <String, dynamic>{
      if (name != null) 'name': name.trim().isEmpty ? 'My Location' : name.trim(),
      if (lat != null) 'latitude': lat,
      if (lng != null) 'longitude': lng,
    };
    if (!_isDevice(location)) {
      final response = await _api.patch('/locations/${location['id']}', changes);
      if (response.statusCode != 200) {
        return ApiService.messageFrom(response, fallback: 'Could not update location');
      }
    } else {
      final list = await _deviceLocations();
      final index = list.indexWhere((l) => l['id'] == location['id']);
      if (index < 0) return 'Location not found';
      list[index] = {...list[index], ...changes};
      await _saveDevice(list);
    }
    final active = await activeLocation();
    if (active != null && '${active['id']}' == '${location['id']}') {
      await setActive({...location, ...changes});
    }
    return null;
  }

  static Future<String?> deleteLocation(Map<String, dynamic> location) async {
    if (!_isDevice(location)) {
      final response = await _api.delete('/locations/${location['id']}');
      if (response.statusCode != 200) {
        return ApiService.messageFrom(response, fallback: 'Could not delete location');
      }
    } else {
      final list = await _deviceLocations();
      list.removeWhere((l) => l['id'] == location['id']);
      await _saveDevice(list);
    }
    final active = await activeLocation();
    if (active != null && '${active['id']}' == '${location['id']}') {
      await setActive(null);
    }
    return null;
  }

  /// The location used by default at checkout, like the web header "Enable" toggle.
  static Future<Map<String, dynamic>?> activeLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activeKey);
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  static Future<void> setActive(Map<String, dynamic>? location) async {
    final prefs = await SharedPreferences.getInstance();
    if (location == null) {
      await prefs.remove(_activeKey);
    } else {
      await prefs.setString(_activeKey, jsonEncode({
        'id': location['id'],
        'name': location['name'],
        'latitude': double.tryParse('${location['latitude']}'),
        'longitude': double.tryParse('${location['longitude']}'),
      }));
    }
  }

  static double? latOf(Map location) => double.tryParse('${location['latitude']}');
  static double? lngOf(Map location) => double.tryParse('${location['longitude']}');
}
