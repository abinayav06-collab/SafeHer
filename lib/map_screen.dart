import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart' show LocationAccuracy;
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'location_helper.dart';
import 'models.dart';
import 'route_service.dart';
import 'ui.dart';
import 'widgets/control_panel.dart';
import 'widgets/safe_map.dart';

const List<String> _routeTypeCycle = ['balanced', 'fastest', 'shortest'];

/// Main tab: map, route search and safety results.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _map = MapController();
  bool _mapReady = false;
  Brightness? _lastBrightness;

  LatLng? _source;
  LatLng? _destination;
  String _sourceLabel = 'Source';
  String _destLabel = 'Destination';
  LatLng? _current;
  String _sourceText = '';
  String _destText = '';
  String? _incidentWarning;
  String _routeType = 'balanced';
  List<ScoredRoute> _results = [];
  List<MedicalFacility> _medical = [];
  bool _isLoading = false;
  bool _isExpanded = true;
  int _selectedRouteIndex = 0;
  MapStyle _mapType = MapStyle.standard;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Follow the app's dark mode: dark tiles in dark mode, standard otherwise.
    final brightness = Theme.of(context).brightness;
    if (_lastBrightness != brightness) {
      _lastBrightness = brightness;
      _mapType = brightness == Brightness.dark ? MapStyle.dark : MapStyle.standard;
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  // ---- map helpers -------------------------------------------------------

  void _moveTo(LatLng point, double zoom) {
    if (_mapReady) _map.move(point, zoom);
  }

  void _fitBounds(LatLng a, LatLng b) {
    if (!_mapReady) return;
    if (a == b) {
      _map.move(a, 15);
      return;
    }
    _map.fitCamera(CameraFit.bounds(
      bounds: LatLngBounds(a, b),
      padding: const EdgeInsets.all(60),
    ));
  }

  Future<void> _showCurrentLocationOnMap() async {
    try {
      if (!await ensureLocationPermission()) return;
      final position = await getCurrentPosition(accuracy: LocationAccuracy.medium);
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() => _current = point);
      _moveTo(point, 14);
    } catch (e) {
      debugPrint('Failed to get location on start: $e');
    }
  }

  // ---- incidents ---------------------------------------------------------

  Future<void> _checkIncidents(String locName) async {
    try {
      // Case-insensitive match on the location name of recent reports
      final data = await Supabase.instance.client
          .from(kReportTable)
          .select()
          .ilike('location', '%$locName%')
          .order('created_at', ascending: false)
          .limit(3);
      if (!mounted) return;
      final rows = data as List;
      if (rows.isNotEmpty) {
        final messages = rows
            .map((d) => '• ${d[kIncidentTypeColumn] ?? 'General'}: ${d['description']}')
            .join('\n\n');
        showAlert('⚠️ Reported Incidents near $locName', messages);
        setState(() => _incidentWarning =
            '⚠️ Incidents reported near $locName: ${rows.length} recent. Check carefully before proceeding.');
      } else {
        setState(() => _incidentWarning = null);
      }
    } catch (e) {
      debugPrint('Incident check failed: $e');
    }
  }

  // ---- selecting places --------------------------------------------------

  void _handleSourceSelect(LocationResult loc) {
    setState(() {
      _source = loc.latLng;
      _sourceLabel = loc.displayName;
    });
    _moveTo(loc.latLng, 13);
    _checkIncidents(loc.displayName);
  }

  void _handleDestSelect(LocationResult loc) {
    setState(() {
      _destination = loc.latLng;
      _destLabel = loc.displayName;
    });
    _moveTo(loc.latLng, 13);
    _checkIncidents(loc.displayName);
  }

  Future<void> _handleUseCurrentLocation() async {
    setState(() => _isLoading = true);
    try {
      if (!await ensureLocationPermission()) {
        showAlert('Permission Denied', 'Please allow location access to use this feature.');
        return;
      }
      final position = await getCurrentPosition();
      final point = LatLng(position.latitude, position.longitude);
      final name = await reverseGeocode(position.latitude, position.longitude) ?? 'Current Location';
      if (!mounted) return;
      setState(() {
        _current = point;
        _sourceText = name;
      });
      _handleSourceSelect(LocationResult(lat: point.latitude, lng: point.longitude, displayName: name));
      _moveTo(point, 15);
    } catch (e) {
      debugPrint('Current location error: $e');
      showAlert('Error', 'Failed to get current location.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleMapTap(LatLng point) {
    final text = '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}';
    if (_source == null) {
      setState(() {
        _source = point;
        _sourceLabel = 'Source';
        _sourceText = text;
      });
    } else if (_destination == null) {
      setState(() {
        _destination = point;
        _destLabel = 'Destination';
        _destText = text;
      });
    }
  }

  // ---- actions -----------------------------------------------------------

  Future<void> _handleRequestMedical() async {
    if (!_mapReady) return;
    final center = _map.camera.center;
    setState(() => _isLoading = true);
    try {
      final facilities = await searchMedicalFacilities(center.latitude, center.longitude, 10);
      if (!mounted) return;
      setState(() => _medical = facilities);
      if (facilities.isEmpty) {
        showAlert('Nothing found', 'No hospitals, clinics or pharmacies found within 10 km of the map centre.');
      }
    } catch (e) {
      debugPrint('Error fetching medical facilities: $e');
      showAlert('Error', 'Failed to fetch medical facilities.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleRouteTypeChange() {
    setState(() {
      final idx = _routeTypeCycle.indexOf(_routeType);
      _routeType = _routeTypeCycle[(idx + 1) % _routeTypeCycle.length];
    });
  }

  Future<void> _handleFindRoute() async {
    final source = _source;
    final destination = _destination;
    if (source == null || destination == null) {
      showAlert('Missing Locations', 'Please select both source and destination.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Fetch incidents, score the routes and add a safe detour if every route is unsafe
      final scored = await fetchIncidentsAndScoreRoutes(_routeType, source, destination);
      if (!mounted) return;
      if (scored.isEmpty) {
        showAlert('No Route', 'No route found between these locations.');
        return;
      }
      setState(() {
        _results = scored;
        _selectedRouteIndex = 0;
      });
      _fitBounds(source, destination);
    } catch (e) {
      debugPrint('Route error: $e');
      showAlert('Error', 'Error calculating route. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleReset() {
    setState(() {
      _source = null;
      _destination = null;
      _sourceText = '';
      _destText = '';
      _incidentWarning = null;
      _results = [];
      _medical = [];
      _routeType = 'balanced';
      _selectedRouteIndex = 0;
    });
    _moveTo(const LatLng(kDefaultLat, kDefaultLng), 13);
  }

  Future<void> _handleLiveShare() async {
    try {
      if (!await ensureLocationPermission()) {
        showAlert('Permission Denied', 'Location permission is required to share your live location.');
        return;
      }
      final point = await getQuickPosition();
      final link = 'https://www.google.com/maps?q=${point.latitude},${point.longitude}';
      await SharePlus.instance.share(
        ShareParams(text: "📍 I'm sharing my live location with you via SafeHer:\n$link"),
      );
    } catch (e) {
      debugPrint('Live share error: $e');
      showAlert('Error', 'Could not share location. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: SafeMap(
            controller: _map,
            mapType: _mapType,
            onMapTypeChange: (t) => setState(() => _mapType = t),
            source: _source,
            sourceLabel: _sourceLabel,
            destination: _destination,
            destLabel: _destLabel,
            current: _current,
            routes: _results,
            selectedRouteIndex: _selectedRouteIndex,
            medical: _medical,
            onTap: _handleMapTap,
            onMapReady: () {
              _mapReady = true;
              _showCurrentLocationOnMap();
            },
            onRequestMedical: _handleRequestMedical,
          ),
        ),
        ControlPanel(
          sourceText: _sourceText,
          destText: _destText,
          onSourceTextChange: (t) => setState(() => _sourceText = t),
          onDestTextChange: (t) => setState(() => _destText = t),
          onSourceSelect: _handleSourceSelect,
          onDestSelect: _handleDestSelect,
          onUseCurrentLocation: _handleUseCurrentLocation,
          routeType: _routeType,
          onRouteTypeChange: _handleRouteTypeChange,
          onFindRoute: _handleFindRoute,
          onReset: _handleReset,
          results: _results,
          selectedRouteIndex: _selectedRouteIndex,
          onRouteSelect: (i) => setState(() => _selectedRouteIndex = i),
          isLoading: _isLoading,
          isExpanded: _isExpanded,
          onToggleExpand: () => setState(() => _isExpanded = !_isExpanded),
          sourceLocation: _source,
          incidentWarning: _incidentWarning,
          onLiveShare: _handleLiveShare,
        ),
      ],
    );
  }
}
