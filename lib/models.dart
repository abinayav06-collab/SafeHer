import 'package:latlong2/latlong.dart';

class LocationResult {
  final double lat;
  final double lng;
  final String displayName;

  const LocationResult({
    required this.lat,
    required this.lng,
    required this.displayName,
  });

  LatLng get latLng => LatLng(lat, lng);
}

class MedicalFacility {
  final double lat;
  final double lng;
  final String name;
  final String type;

  const MedicalFacility({
    required this.lat,
    required this.lng,
    required this.name,
    required this.type,
  });
}

class Incident {
  final double lat;
  final double lng;
  final String? type;

  const Incident({required this.lat, required this.lng, this.type});
}

class RouteData {
  final double distance; // metres
  final double duration; // seconds
  final List<LatLng> points;
  final String routeLabel;

  const RouteData({
    required this.distance,
    required this.duration,
    required this.points,
    required this.routeLabel,
  });
}

class ScoredRoute {
  int index;
  final double distance;
  final double duration;
  final List<LatLng> points;
  final double score;
  bool isUnsafe;
  String? unsafeReason;
  String safetyDetail;
  final String routeLabel;

  ScoredRoute({
    required this.index,
    required this.distance,
    required this.duration,
    required this.points,
    required this.score,
    required this.isUnsafe,
    required this.unsafeReason,
    required this.safetyDetail,
    required this.routeLabel,
  });
}
