import 'package:flutter/material.dart';
import '../services/localization_service.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../widgets/orion_ui.dart';

/// Opened from the profile, or from checkout with [selectMode] to pick the delivery place.
/// In select mode it pops with `{name, latitude, longitude, id?}`.
class SavedLocationsScreen extends StatefulWidget {
  final bool selectMode;
  const SavedLocationsScreen({super.key, this.selectMode = false});

  @override
  State<SavedLocationsScreen> createState() => _SavedLocationsScreenState();
}

class _SavedLocationsScreenState extends State<SavedLocationsScreen> {
  List<Map<String, dynamic>> _locations = [];
  Map<String, dynamic>? _active;
  bool _loading = true;
  bool _detecting = false;
  String? _detectMessage;
  double? _foundLat;
  double? _foundLng;
  final _nameController = TextEditingController();
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      LocationService.savedLocations(),
      LocationService.activeLocation(),
    ]);
    if (!mounted) return;
    setState(() {
      _locations = results[0] as List<Map<String, dynamic>>;
      _active = results[1] as Map<String, dynamic>?;
      _loading = false;
    });
  }

  bool _isActive(Map location) => _active != null && '${_active!['id']}' == '${location['id']}';

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _detect() async {
    setState(() {
      _detecting = true;
      _detectMessage = 'Getting Location...';
      _foundLat = null;
      _foundLng = null;
    });
    final result = await LocationService.current(forceRefresh: true);
    if (!mounted) return;
    setState(() {
      _detecting = false;
      if (result.ok) {
        _foundLat = result.lat;
        _foundLng = result.lng;
        _detectMessage = 'Location Found';
        if (_nameController.text.trim().isEmpty) {
          _nameController.text = 'My Location';
          _nameController.selection = TextSelection(baseOffset: 0, extentOffset: _nameController.text.length);
        }
      } else {
        _detectMessage = result.message;
      }
    });
  }

  Future<void> _saveFound() async {
    if (_foundLat == null || _foundLng == null) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _toast('Enter a name for this location (e.g. Home, Office)');
      return;
    }
    setState(() => _busy.add('new'));
    final error = await LocationService.saveLocation(name, _foundLat!, _foundLng!);
    if (!mounted) return;
    setState(() => _busy.remove('new'));
    if (error != null) {
      _toast(error);
      return;
    }
    _toast('Location saved successfully');
    _nameController.clear();
    setState(() {
      _foundLat = null;
      _foundLng = null;
      _detectMessage = null;
    });
    await _load();
  }

  Future<void> _toggleActive(Map<String, dynamic> location) async {
    if (_isActive(location)) {
      await LocationService.setActive(null);
      _toast('Location disabled');
    } else {
      await LocationService.setActive(location);
      _toast('Location enabled');
    }
    await _load();
  }

  Future<void> _edit(Map<String, dynamic> location) async {
    final name = TextEditingController(text: location['name']?.toString() ?? '');
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit location'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g., Home, Office'),
            ),
            const SizedBox(height: 12),
            Text(
              'Lat: ${LocationService.latOf(location)?.toStringAsFixed(4)}, Lng: ${LocationService.lngOf(location)?.toStringAsFixed(4)}',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton.icon(
            onPressed: () => Navigator.pop(context, 'move'),
            icon: const Icon(Icons.my_location, size: 18),
            label: const Text('Move here'),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(context, 'rename'), child: const Text('Save')),
        ],
      ),
    );
    if (action == null || !mounted) return;
    final id = '${location['id']}';
    setState(() => _busy.add(id));
    String? error;
    if (action == 'move') {
      final result = await LocationService.current(forceRefresh: true);
      error = result.ok
          ? await LocationService.updateLocation(location, name: name.text, lat: result.lat, lng: result.lng)
          : result.message;
    } else {
      error = await LocationService.updateLocation(location, name: name.text);
    }
    if (!mounted) return;
    setState(() => _busy.remove(id));
    _toast(error ?? 'Location updated successfully');
    await _load();
  }

  Future<void> _delete(Map<String, dynamic> location) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Are you sure?'),
        content: const Text('Are you sure you want to delete this saved location?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, delete it!'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final error = await LocationService.deleteLocation(location);
    if (!mounted) return;
    _toast(error ?? 'Location has been deleted.');
    await _load();
  }

  void _pick(Map<String, dynamic> location) async {
    await LocationService.setActive(location);
    if (mounted) Navigator.pop(context, location);
  }

  @override
  Widget build(BuildContext context) {
    final loc = LocalizationService.of(context);
    return OrionSoftScaffold(
      appBar: AppBar(
        title: Text(loc.translate('Saved Locations')),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (widget.selectMode)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        loc.translate('Choose or add the location for this order'),
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
                      ),
                    ),
                  OrionSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          loc.translate('Add a place'),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.inkStrong),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          loc.translate('Get your current position, give it a name, then save it for later.'),
                          style: const TextStyle(color: AppColors.muted, height: 1.35),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: _detecting ? null : _detect,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryDark,
                            side: const BorderSide(color: AppColors.primary),
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: _detecting
                              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.my_location_rounded),
                          label: Text(loc.translate('Get Current Location')),
                        ),
                        if (_detectMessage != null && _foundLat == null) ...[
                          const SizedBox(height: 10),
                          Text(
                            loc.translate(_detectMessage!),
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                        if (_foundLat != null && _foundLng != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.primaryWash,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.primary.withOpacity(0.18)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, color: AppColors.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${loc.translate('Location Found')}\nLat: ${_foundLat!.toStringAsFixed(4)}, Lng: ${_foundLng!.toStringAsFixed(4)}',
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _nameController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _busy.contains('new') ? null : _saveFound(),
                            decoration: InputDecoration(
                              labelText: loc.translate('Location name'),
                              hintText: 'e.g., Home, Office, Shop',
                              prefixIcon: const Icon(Icons.bookmark_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OrionGradientButton(
                            label: _busy.contains('new')
                                ? loc.translate('Saving...')
                                : loc.translate('Save this location'),
                            icon: Icons.save_rounded,
                            loading: _busy.contains('new'),
                            onPressed: _busy.contains('new') ? null : _saveFound,
                          ),
                          if (widget.selectMode) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.pop(context, {
                                'name': _nameController.text.trim().isEmpty
                                    ? loc.translate('Current location')
                                    : _nameController.text.trim(),
                                'latitude': _foundLat,
                                'longitude': _foundLng,
                              }),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primaryDark,
                                side: const BorderSide(color: AppColors.border),
                                minimumSize: const Size.fromHeight(48),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.check_rounded),
                              label: Text(loc.translate('Use without saving')),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const OrionSectionHeader(title: 'Your places'),
                  const SizedBox(height: 10),
                  if (_locations.isEmpty)
                    OrionSurfaceCard(
                      child: Column(
                        children: [
                          const Icon(Icons.location_off_outlined, size: 48, color: AppColors.subtle),
                          const SizedBox(height: 8),
                          Text(loc.translate('No saved locations yet.'), style: const TextStyle(color: AppColors.muted)),
                        ],
                      ),
                    ),
                  ..._locations.map((location) {
                    final active = _isActive(location);
                    final busy = _busy.contains('${location['id']}');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: OrionSurfaceCard(
                        padding: const EdgeInsets.all(12),
                        onTap: widget.selectMode ? () => _pick(location) : null,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: active ? AppColors.primarySoft : AppColors.surfaceSoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: active ? AppColors.primary : AppColors.subtle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    location['name']?.toString() ?? 'My Location',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkStrong),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${LocationService.latOf(location)?.toStringAsFixed(4)}, ${LocationService.lngOf(location)?.toStringAsFixed(4)}',
                                    style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
                                  ),
                                  if (active)
                                    const Padding(
                                      padding: EdgeInsets.only(top: 4),
                                      child: Text('Active', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                                    ),
                                ],
                              ),
                            ),
                            if (busy)
                              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                            else ...[
                              if (!widget.selectMode)
                                IconButton(
                                  tooltip: loc.translate(active ? 'Disable' : 'Enable'),
                                  onPressed: () => _toggleActive(location),
                                  icon: Icon(
                                    active ? Icons.toggle_on_rounded : Icons.toggle_off_outlined,
                                    color: active ? AppColors.primary : AppColors.subtle,
                                    size: 30,
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Edit',
                                onPressed: () => _edit(location),
                                icon: const Icon(Icons.edit_outlined, color: AppColors.muted),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                onPressed: () => _delete(location),
                                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
