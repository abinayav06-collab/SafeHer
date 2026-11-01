import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'models.dart';

const String _osrmBase = 'https://router.project-osrm.org/route/v1/driving';
const Duration _requestTimeout = Duration(seconds: 25);

// Browsers do not allow overriding User-Agent, so only send it on mobile.
Map<String, String> _headers([Map<String, String> extra = const {}]) => {
      if (!kIsWeb) 'User-Agent': 'SafeHer/1.0 (com.safeher.safeher)',
      'Accept': 'application/json',
      ...extra,
    };

const List<String> _overpassEndpoints = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
  'https://lz4.overpass-api.de/api/interpreter',
  'https://z.overpass-api.de/api/interpreter',
];

Future<http.Response> _getWithRetry(Uri url, {int retries = 2}) async {
  for (var attempt = 0; attempt <= retries; attempt++) {
    final response = await http.get(url, headers: _headers()).timeout(_requestTimeout);
    if (response.statusCode >= 200 && response.statusCode < 300) return response;
    if (response.statusCode == 503 && attempt < retries) {
      // Service temporarily unavailable: wait, then retry.
      await Future.delayed(Duration(milliseconds: 1500 * (attempt + 1)));
      continue;
    }
    throw Exception('API error: ${response.statusCode} ${response.reasonPhrase}');
  }
  throw Exception('API request failed after retries');
}

Future<List<dynamic>?> _overpass(String query, List<String> endpoints) async {
  for (final url in endpoints) {
    try {
      final response = await http
          .post(
            Uri.parse(url),
            headers: _headers(),
            body: {'data': query}, // sent as application/x-www-form-urlencoded
          )
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        debugPrint('Overpass API $url failed with status: ${response.statusCode}');
        continue;
      }
      final data = jsonDecode(response.body);
      if (data is Map && data['elements'] is List) return data['elements'] as List;
    } catch (e) {
      debugPrint('Error connecting to Overpass API $url: $e');
    }
  }
  return null;
}

double? _elementCoord(Map el, String key) {
  final direct = el[key == 'lng' ? 'lon' : 'lat'];
  if (direct is num) return direct.toDouble();
  final center = el['center'];
  if (center is Map) {
    final v = center[key == 'lng' ? 'lon' : 'lat'];
    if (v is num) return v.toDouble();
  }
  return null;
}

/// Search places in India by name (OpenStreetMap Nominatim).
Future<List<LocationResult>> searchLocation(String query, {int limit = 8}) async {
  var searchQuery = query;
  if (!query.contains(',')) searchQuery += ', India';

  final url = Uri.https('nominatim.openstreetmap.org', '/search', {
    'format': 'json',
    'q': searchQuery,
    'limit': '$limit',
    'countrycodes': 'in',
    'addressdetails': '1',
  });
  final response = await _getWithRetry(url);
  final data = jsonDecode(response.body) as List;
  return data
      .map((item) => LocationResult(
            lat: double.parse(item['lat'].toString()),
            lng: double.parse(item['lon'].toString()),
            displayName: item['display_name'] as String,
          ))
      .toList();
}

/// Turn coordinates into a readable place name. Returns null if unavailable.
Future<String?> reverseGeocode(double lat, double lng) async {
  try {
    final url = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'json',
      'lat': '$lat',
      'lon': '$lng',
    });
    final response = await _getWithRetry(url, retries: 0);
    final data = jsonDecode(response.body) as Map;
    final address = data['address'];
    if (address is Map) {
      final parts = [
        address['road'],
        address['suburb'],
        address['city'] ?? address['town'] ?? address['village'],
        address['state'],
      ].whereType<String>().toList();
      if (parts.isNotEmpty) return parts.join(', ');
    }
    return data['display_name'] as String?;
  } catch (e) {
    debugPrint('Reverse geocode failed: $e');
    return null;
  }
}

/// Hospitals, clinics and pharmacies around a point (OpenStreetMap Overpass).
Future<List<MedicalFacility>> searchMedicalFacilities(
    double lat, double lng, double radiusKm) async {
  final radius = (radiusKm * 1000).round();
  final query = '''
    [out:json][timeout:25];
    (
      node["amenity"="hospital"](around:$radius,$lat,$lng);
      node["amenity"="clinic"](around:$radius,$lat,$lng);
      node["amenity"="pharmacy"](around:$radius,$lat,$lng);
    );
    out center;
  ''';

  final elements = await _overpass(query, _overpassEndpoints);
  if (elements == null) {
    debugPrint('All Overpass API endpoints failed.');
    return [];
  }
  final result = <MedicalFacility>[];
  for (final el in elements.whereType<Map>()) {
    final elLat = _elementCoord(el, 'lat');
    final elLng = _elementCoord(el, 'lng');
    if (elLat == null || elLng == null) continue;
    final tags = el['tags'] is Map ? el['tags'] as Map : const {};
    result.add(MedicalFacility(
      lat: elLat,
      lng: elLng,
      name: (tags['name'] as String?) ?? 'Medical Facility',
      type: (tags['amenity'] as String?) ?? 'medical',
    ));
  }
  return result;
}

/// Up to 3 nearby towns / suburbs / villages within 20 km.
Future<List<LocationResult>> suggestNearbyDestinations(double lat, double lng) async {
  final query = '''
    [out:json][timeout:15];
    (
      node["place"~"town|suburb|village"](around:20000,$lat,$lng);
    );
    out center limit 10;
  ''';

  final elements = await _overpass(query, _overpassEndpoints.take(3).toList());
  if (elements == null) return [];

  final unique = <String, LocationResult>{};
  for (final el in elements.whereType<Map>()) {
    final tags = el['tags'] is Map ? el['tags'] as Map : null;
    final name = tags?['name'] as String?;
    final elLat = _elementCoord(el, 'lat');
    final elLng = _elementCoord(el, 'lng');
    if (name == null || elLat == null || elLng == null) continue;
    unique[name] = LocationResult(lat: elLat, lng: elLng, displayName: name);
  }
  return unique.values.take(3).toList();
}

List<LatLng> _parseGeometry(dynamic geometry) {
  final coords = (geometry is Map ? geometry['coordinates'] : null) as List?;
  if (coords == null) return const [];
  return coords
      .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
      .toList();
}

/// Route that goes through one extra waypoint, or null if it could not be fetched.
Future<Map<String, dynamic>?> _routeVia(LatLng source, LatLng wp, LatLng destination) async {
  try {
    final url = Uri.parse(
        '$_osrmBase/${source.longitude},${source.latitude};${wp.longitude},${wp.latitude};'
        '${destination.longitude},${destination.latitude}?overview=full&geometries=geojson');
    final response = await _getWithRetry(url);
    final data = jsonDecode(response.body);
    final routes = data['routes'] as List?;
    if (routes != null && routes.isNotEmpty) return routes.first as Map<String, dynamic>;
  } catch (_) {
    // Skip failed route.
  }
  return null;
}

/// Direct route with alternatives, plus waypoint-based alternatives (max 3 routes).
Future<List<RouteData>> fetchRoutes(LatLng source, LatLng destination) async {
  final routes = <RouteData>[];

  // 1. Direct route with alternatives
  try {
    final url = Uri.parse(
        '$_osrmBase/${source.longitude},${source.latitude};${destination.longitude},${destination.latitude}'
        '?alternatives=3&overview=full&geometries=geojson');
    final response = await _getWithRetry(url);
    final data = jsonDecode(response.body);
    final found = data['routes'] as List?;
    if (found != null) {
      for (var i = 0; i < found.length; i++) {
        final r = found[i];
        routes.add(RouteData(
          distance: (r['distance'] as num).toDouble(),
          duration: (r['duration'] as num).toDouble(),
          points: _parseGeometry(r['geometry']),
          routeLabel: i == 0 ? 'Direct Route' : 'Alt Route $i',
        ));
      }
    }
  } catch (_) {
    // Continue to waypoint routes
  }

  // 2. Waypoint-based alternatives
  final midLat = (source.latitude + destination.latitude) / 2;
  final midLng = (source.longitude + destination.longitude) / 2;
  final dLat = destination.latitude - source.latitude;
  final dLng = destination.longitude - source.longitude;
  final dist = math.sqrt(dLat * dLat + dLng * dLng);

  // Scale the offset with the distance between the two points
  final offsetScale = math.max(0.08, math.min(0.25, dist * 0.4));

  final waypoints = [
    (LatLng(midLat + dLng * offsetScale, midLng - dLat * offsetScale), 'Route via North'),
    (LatLng(midLat - dLng * offsetScale, midLng + dLat * offsetScale), 'Route via South'),
    (LatLng(midLat + dLng * offsetScale * 0.6, midLng + dLat * offsetScale * 0.6), 'Route via East'),
    (LatLng(midLat - dLng * offsetScale * 0.6, midLng - dLat * offsetScale * 0.6), 'Route via West'),
  ];

  final results = await Future.wait(waypoints.map((wp) async {
    final route = await _routeVia(source, wp.$1, destination);
    return route == null ? null : (route, wp.$2);
  }));

  for (final result in results) {
    if (routes.length >= 3) break;
    if (result == null) continue;

    final r = result.$1;
    final distance = (r['distance'] as num).toDouble();
    // Only add if meaningfully different (>3% distance difference from all existing)
    final isDifferent = routes.every(
        (existing) => (existing.distance - distance).abs() / math.max(existing.distance, 1) > 0.03);
    if (isDifferent) {
      routes.add(RouteData(
        distance: distance,
        duration: (r['duration'] as num).toDouble(),
        points: _parseGeometry(r['geometry']),
        routeLabel: result.$2,
      ));
    }
  }

  return routes.take(3).toList();
}

double _normalize(double value, double min, double max) {
  if (max == min) return 0;
  return (value - min) / (max - min);
}

// Roughly 500 m (0.005 degrees, squared).
const double _thresholdSq = 0.000025;

bool _isNear(LatLng p, Incident inc) {
  final dLat = p.latitude - inc.lat;
  final dLng = p.longitude - inc.lng;
  return dLat * dLat + dLng * dLng < _thresholdSq;
}

/// Rank routes by distance, time and a penalty for each nearby incident (lower is better).
List<ScoredRoute> scoreRoutes(
    List<RouteData> routes, String routeType, List<Incident> incidents) {
  var distanceWeight = 0.5;
  var timeWeight = 0.5;
  if (routeType == 'fastest') {
    distanceWeight = 0.2;
    timeWeight = 0.8;
  } else if (routeType == 'shortest') {
    distanceWeight = 0.8;
    timeWeight = 0.2;
  }
  final totalWeight = distanceWeight + timeWeight;
  distanceWeight /= totalWeight;
  timeWeight /= totalWeight;

  final distances = routes.map((r) => r.distance);
  final durations = routes.map((r) => r.duration);
  final minDist = distances.reduce(math.min);
  final maxDist = distances.reduce(math.max);
  final minTime = durations.reduce(math.min);
  final maxTime = durations.reduce(math.max);

  final scored = <ScoredRoute>[];
  for (var index = 0; index < routes.length; index++) {
    final r = routes[index];
    final normDist = _normalize(r.distance, minDist, maxDist);
    final normTime = _normalize(r.duration, minTime, maxTime);

    var incidentPenalty = 0.0;
    var encountered = 0;
    final encounteredTypes = <String>{};

    for (final inc in incidents) {
      // Stop checking further points on the route for this specific incident once found.
      if (r.points.any((p) => _isNear(p, inc))) {
        incidentPenalty += 0.4; // Heavy penalty for each nearby incident
        encountered++;
        if (inc.type != null) encounteredTypes.add(inc.type!);
      }
    }

    final finalScore = distanceWeight * normDist + timeWeight * normTime + incidentPenalty;

    final checked = incidents.length;
    var detail =
        '✅ Route analyzed against $checked recent incident reports (Harassment, Robbery, Poor Lighting, Assault, Suspicious Activity). No reported incidents found within 500m of this route. This path is considered safe for travel.';
    String? unsafeText;

    if (encountered > 0) {
      unsafeText = '$encountered Incident${encountered > 1 ? 's' : ''}';
      final typeList = encounteredTypes.isNotEmpty ? encounteredTypes.join(', ') : 'Unknown';
      detail =
          '⚠️ Route analyzed against $checked recent reports. This route passes within 500m of $encountered reported incident${encountered > 1 ? 's' : ''}: $typeList. These incidents were reported by users in this area. We recommend choosing a safer alternative.';
    }

    scored.add(ScoredRoute(
      index: index,
      distance: r.distance,
      duration: r.duration,
      points: r.points,
      score: double.parse(finalScore.toStringAsFixed(4)),
      isUnsafe: incidentPenalty > 0,
      unsafeReason: unsafeText,
      safetyDetail: detail,
      routeLabel: r.routeLabel,
    ));
  }

  scored.sort((a, b) => a.score.compareTo(b.score));
  return scored;
}

bool _isRouteSafe(List<LatLng> points, List<Incident> incidents) {
  if (incidents.isEmpty || points.isEmpty) return true;
  return !incidents.any((inc) => points.any((p) => _isNear(p, inc)));
}

/// Latest reported incidents that have coordinates.
Future<List<Incident>> fetchIncidents() async {
  try {
    final data = await Supabase.instance.client
        .from(kReportTable)
        .select('lat, lng, $kIncidentTypeColumn')
        .not('lat', 'is', null)
        .order('created_at', ascending: false)
        .limit(200);
    return (data as List)
        .where((row) => row['lat'] is num && row['lng'] is num)
        .map((row) => Incident(
              lat: (row['lat'] as num).toDouble(),
              lng: (row['lng'] as num).toDouble(),
              type: row[kIncidentTypeColumn] as String?,
            ))
        .toList();
  } catch (e) {
    debugPrint('Could not load incidents: $e');
    return [];
  }
}

/// Fetch routes, score them against reported incidents and, if every route is
/// unsafe, try to generate a detour that avoids all known incidents.
Future<List<ScoredRoute>> fetchIncidentsAndScoreRoutes(
    String routeType, LatLng source, LatLng destination) async {
  final baseRoutes = await fetchRoutes(source, destination);
  if (baseRoutes.isEmpty) return [];

  final incidents = await fetchIncidents();
  final scored = scoreRoutes(baseRoutes, routeType, incidents);

  final allUnsafe = scored.every((r) => r.isUnsafe);
  if (!allUnsafe || incidents.isEmpty) return scored;

  final midLat = (source.latitude + destination.latitude) / 2;
  final midLng = (source.longitude + destination.longitude) / 2;
  final dLat = destination.latitude - source.latitude;
  final dLng = destination.longitude - source.longitude;

  var safeRouteFound = false;
  // Try 5 escalating offset scales
  for (final offset in const [0.15, 0.3, 0.5, 0.8, 1.2]) {
    if (safeRouteFound) break;

    // 8 directions around the route
    final directions = [
      LatLng(midLat + dLng * offset, midLng - dLat * offset), // North
      LatLng(midLat - dLng * offset, midLng + dLat * offset), // South
      LatLng(midLat + dLng * offset * 0.7, midLng + dLat * offset * 0.7), // NE
      LatLng(midLat - dLng * offset * 0.7, midLng - dLat * offset * 0.7), // SW
      LatLng(midLat + offset * 0.5, midLng + offset * 0.5), // East-ish
      LatLng(midLat - offset * 0.5, midLng - offset * 0.5), // West-ish
      LatLng(source.latitude + dLat * 0.25 + dLng * offset,
          source.longitude + dLng * 0.25 - dLat * offset), // Quarter-North
      LatLng(source.latitude + dLat * 0.75 - dLng * offset,
          source.longitude + dLng * 0.75 + dLat * offset), // ThreeQ-South
    ];

    for (final wp in directions) {
      if (safeRouteFound) break;
      final detour = await _routeVia(source, wp, destination);
      if (detour == null) continue;

      final points = _parseGeometry(detour['geometry']);
      if (!_isRouteSafe(points, incidents)) continue;

      final safeRoute = RouteData(
        distance: (detour['distance'] as num).toDouble(),
        duration: (detour['duration'] as num).toDouble(),
        points: points,
        routeLabel: 'Safe Detour Route',
      );
      final scoredDetour = scoreRoutes([safeRoute], routeType, incidents).first
        ..isUnsafe = false
        ..unsafeReason = null
        ..safetyDetail =
            '✅ This alternative route was specifically generated to safely bypass all ${incidents.length} reported incidents in this area. It avoids all known danger zones.';
      scored.add(scoredDetour);
      safeRouteFound = true;
    }
  }

  // Safe routes first
  if (safeRouteFound) {
    scored.sort((a, b) {
      if (a.isUnsafe && !b.isUnsafe) return 1;
      if (!a.isUnsafe && b.isUnsafe) return -1;
      return a.score.compareTo(b.score);
    });
    for (var i = 0; i < scored.length; i++) {
      scored[i].index = i;
    }
  }
  return scored;
}
