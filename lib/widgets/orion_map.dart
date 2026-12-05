import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../theme/app_colors.dart';

/// Soft professional map styling for Orioni Gas.
class OrionMapStyle {
  OrionMapStyle._();

  static const String light = '''
[
  {"elementType":"geometry","stylers":[{"color":"#f4f7f5"}]},
  {"elementType":"labels.text.fill","stylers":[{"color":"#3d4750"}]},
  {"elementType":"labels.text.stroke","stylers":[{"color":"#ffffff"}]},
  {"featureType":"administrative","elementType":"geometry.stroke","stylers":[{"color":"#c5d5cb"}]},
  {"featureType":"poi","elementType":"geometry","stylers":[{"color":"#e8f0eb"}]},
  {"featureType":"poi.park","elementType":"geometry","stylers":[{"color":"#d7ebe0"}]},
  {"featureType":"poi","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
  {"featureType":"road","elementType":"geometry","stylers":[{"color":"#ffffff"}]},
  {"featureType":"road","elementType":"geometry.stroke","stylers":[{"color":"#d5e0d9"}]},
  {"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#e7f2ec"}]},
  {"featureType":"road.highway","elementType":"geometry.stroke","stylers":[{"color":"#b9d2c3"}]},
  {"featureType":"transit","stylers":[{"visibility":"off"}]},
  {"featureType":"water","elementType":"geometry","stylers":[{"color":"#c9e4f5"}]}
]
''';

}

class OrionMapCamera {
  OrionMapCamera._();

  static Future<void> fit(
    GoogleMapController? controller,
    List<LatLng> points, {
    double padding = 72,
    double maxZoom = 16.5,
  }) async {
    if (controller == null || points.isEmpty) return;
    try {
      if (points.length == 1) {
        await controller.animateCamera(CameraUpdate.newLatLngZoom(points.first, 15));
        return;
      }

      var minLat = points.first.latitude;
      var maxLat = points.first.latitude;
      var minLng = points.first.longitude;
      var maxLng = points.first.longitude;
      for (final p in points) {
        minLat = minLat < p.latitude ? minLat : p.latitude;
        maxLat = maxLat > p.latitude ? maxLat : p.latitude;
        minLng = minLng < p.longitude ? minLng : p.longitude;
        maxLng = maxLng > p.longitude ? maxLng : p.longitude;
      }

      // Identical / nearly identical points crash LatLngBounds on some devices.
      if ((maxLat - minLat).abs() < 0.00015 && (maxLng - minLng).abs() < 0.00015) {
        await controller.animateCamera(CameraUpdate.newLatLngZoom(points.first, 15));
        return;
      }

      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(minLat, minLng),
            northeast: LatLng(maxLat, maxLng),
          ),
          padding,
        ),
      );

      final zoom = await controller.getZoomLevel();
      if (zoom > maxZoom) {
        await controller.animateCamera(CameraUpdate.zoomTo(maxZoom));
      }
    } catch (_) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(points.first, 14));
    }
  }
}

class OrionMapMarkers {
  OrionMapMarkers._();

  static Future<BitmapDescriptor> pin({
    required Color fill,
    Color ring = Colors.white,
    IconData icon = Icons.place_rounded,
  }) async {
    const size = 96.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final center = const Offset(size / 2, size / 2 - 4);

    final shadow = Paint()
      ..color = Colors.black.withOpacity(0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(center.translate(0, 4), 24, shadow);

    canvas.drawCircle(center, 28, Paint()..color = ring);
    canvas.drawCircle(center, 22, Paint()..color = fill);

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
        fontSize: 26,
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        color: Colors.white,
      ),
    );
    textPainter.layout();
    textPainter.paint(canvas, center - Offset(textPainter.width / 2, textPainter.height / 2));

    final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(bytes!.buffer.asUint8List());
  }
}

class OrionMapFab extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  const OrionMapFab({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Tooltip(
          message: tooltip ?? '',
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: AppColors.primaryDark, size: 22),
          ),
        ),
      ),
    );
  }
}
