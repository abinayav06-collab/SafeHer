import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config.dart';
import '../models.dart';
import '../ui.dart';

enum MapStyle { standard, satellite, terrain, dark }

extension MapStyleInfo on MapStyle {
  String get label => switch (this) {
        MapStyle.standard => 'Standard',
        MapStyle.satellite => 'Satellite',
        MapStyle.terrain => 'Terrain',
        MapStyle.dark => 'Dark',
      };

  IconData get icon => switch (this) {
        MapStyle.standard => Icons.map,
        MapStyle.satellite => Icons.satellite_alt,
        MapStyle.terrain => Icons.terrain,
        MapStyle.dark => Icons.dark_mode,
      };

  String get urlTemplate => switch (this) {
        MapStyle.standard => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        MapStyle.satellite =>
          'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        MapStyle.terrain => 'https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png',
        // CARTO's dark tiles now require an API key, so dark mode uses the standard
        // OpenStreetMap tiles with a dark colour filter instead (see TileLayer.tileBuilder).
        MapStyle.dark => 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      };

  List<String> get subdomains => switch (this) {
        MapStyle.terrain => const ['a', 'b', 'c'],
        _ => const [],
      };

  double get maxZoom => switch (this) {
        MapStyle.terrain => 17,
        _ => 19,
      };
}

/// Map with markers, route lines and the floating map buttons.
class SafeMap extends StatefulWidget {
  final MapController controller;
  final MapStyle mapType;
  final ValueChanged<MapStyle> onMapTypeChange;
  final LatLng? source;
  final String sourceLabel;
  final LatLng? destination;
  final String destLabel;
  final LatLng? current;
  final List<ScoredRoute> routes;
  final int selectedRouteIndex;
  final List<MedicalFacility> medical;
  final ValueChanged<LatLng> onTap;
  final VoidCallback onMapReady;
  final VoidCallback onRequestMedical;

  const SafeMap({
    super.key,
    required this.controller,
    required this.mapType,
    required this.onMapTypeChange,
    required this.source,
    required this.sourceLabel,
    required this.destination,
    required this.destLabel,
    required this.current,
    required this.routes,
    required this.selectedRouteIndex,
    required this.medical,
    required this.onTap,
    required this.onMapReady,
    required this.onRequestMedical,
  });

  @override
  State<SafeMap> createState() => _SafeMapState();
}

class _SafeMapState extends State<SafeMap> {
  bool _pickerOpen = false;

  void _showLabel(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
  }

  void _zoom(double delta) {
    final camera = widget.controller.camera;
    widget.controller.move(camera.center, (camera.zoom + delta).clamp(2, widget.mapType.maxZoom));
  }

  Widget _dot(Color color, double size, {Widget? child}) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)],
        ),
        alignment: Alignment.center,
        child: child,
      );

  Marker _pin(LatLng point, Color color, String label) => Marker(
        point: point,
        width: 34,
        height: 34,
        child: GestureDetector(
          onTap: () => _showLabel(label),
          child: _dot(color, 28, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle))),
        ),
      );

  List<Polyline> _polylines() {
    // Selected route is drawn last so it sits on top of the others.
    final order = [
      for (var i = widget.routes.length - 1; i >= 0; i--)
        if (i != widget.selectedRouteIndex) i,
      if (widget.selectedRouteIndex < widget.routes.length) widget.selectedRouteIndex,
    ];
    return [
      for (final i in order)
        Polyline(
          points: widget.routes[i].points,
          color: (widget.routes[i].isUnsafe ? kRed : (i < kRouteColors.length ? kRouteColors[i] : kGrey))
              .withValues(alpha: i == widget.selectedRouteIndex ? 1.0 : 0.4),
          strokeWidth: i == widget.selectedRouteIndex ? 8 : 4,
          // Unsafe routes are dashed as a warning.
          pattern: widget.routes[i].isUnsafe
              ? StrokePattern.dashed(segments: const [5, 10])
              : const StrokePattern.solid(),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final top = MediaQuery.of(context).padding.top + 12;
    final type = widget.mapType;

    Widget roundButton(IconData icon, Color color, VoidCallback onTap, {String? tooltip}) => Material(
          color: p.dark ? const Color(0xFF1C1C1E) : const Color(0xEBFFFFFF),
          elevation: 3,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Tooltip(
              message: tooltip ?? '',
              child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 18, color: p.dark ? Colors.white : color)),
            ),
          ),
        );

    return Stack(
      children: [
        FlutterMap(
          mapController: widget.controller,
          options: MapOptions(
            initialCenter: const LatLng(kDefaultLat, kDefaultLng),
            initialZoom: 13,
            onTap: (_, point) {
              setState(() => _pickerOpen = false);
              widget.onTap(point);
            },
            onMapReady: widget.onMapReady,
          ),
          children: [
            TileLayer(
              // Changing the key makes the layer reload when the style changes.
              key: ValueKey(type),
              urlTemplate: type.urlTemplate,
              subdomains: type.subdomains,
              maxZoom: type.maxZoom,
              userAgentPackageName: 'com.safeher.safeher',
              tileBuilder: type == MapStyle.dark ? darkModeTileBuilder : null,
            ),
            PolylineLayer(polylines: _polylines()),
            MarkerLayer(markers: [
              for (final m in widget.medical)
                Marker(
                  point: LatLng(m.lat, m.lng),
                  width: 28,
                  height: 28,
                  child: GestureDetector(
                    onTap: () => _showLabel('${m.name} (${m.type})'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF2D55),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 5, offset: Offset(0, 2))],
                      ),
                      child: const Icon(Icons.medical_services, size: 12, color: Colors.white),
                    ),
                  ),
                ),
              if (widget.current != null)
                Marker(
                  point: widget.current!,
                  width: 28,
                  height: 28,
                  child: GestureDetector(onTap: () => _showLabel('You are here'), child: _dot(kBlue, 22)),
                ),
              if (widget.source != null) _pin(widget.source!, kGreen, widget.sourceLabel),
              if (widget.destination != null) _pin(widget.destination!, kRed, widget.destLabel),
            ]),
            RichAttributionWidget(
              alignment: AttributionAlignment.bottomLeft,
              attributions: [TextSourceAttribution(type.label == 'Satellite' ? '© Esri' : '© OpenStreetMap contributors')],
            ),
          ],
        ),
        // Map style + medical buttons (top-left)
        Positioned(
          top: top,
          left: 12,
          child: Column(children: [
            roundButton(Icons.layers, kBlue, () => setState(() => _pickerOpen = !_pickerOpen), tooltip: 'Map style'),
            const SizedBox(height: 12),
            roundButton(Icons.local_hospital, const Color(0xFFFF2D55), widget.onRequestMedical,
                tooltip: 'Nearby hospitals, clinics and pharmacies'),
          ]),
        ),
        // Zoom buttons (top-right)
        Positioned(
          top: top,
          right: 12,
          child: Column(children: [
            roundButton(Icons.add, kBlue, () => _zoom(1), tooltip: 'Zoom in'),
            const SizedBox(height: 8),
            roundButton(Icons.remove, kBlue, () => _zoom(-1), tooltip: 'Zoom out'),
          ]),
        ),
        if (_pickerOpen)
          Positioned(
            top: top,
            left: 64,
            child: Material(
              color: p.dark ? const Color(0xFF1C1C1E) : const Color(0xF2FFFFFF),
              elevation: 6,
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 170),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final t in MapStyle.values)
                      InkWell(
                        onTap: () {
                          setState(() => _pickerOpen = false);
                          widget.onMapTypeChange(t);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          child: Row(children: [
                            Icon(t.icon, size: 16, color: t == type ? kBlue : kGrey),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(t.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: t == type ? FontWeight.w600 : FontWeight.w400,
                                    color: t == type ? kBlue : p.text,
                                  )),
                            ),
                            if (t == type) const Icon(Icons.check, size: 14, color: kBlue),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
