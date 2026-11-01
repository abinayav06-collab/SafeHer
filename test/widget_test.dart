import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:safeher/models.dart';
import 'package:safeher/route_service.dart';

RouteData _route(String label, double distance, double duration, List<LatLng> points) =>
    RouteData(distance: distance, duration: duration, points: points, routeLabel: label);

void main() {
  // Two routes between the same points; the shorter one passes through an incident.
  final shortRoute = _route('Short', 5000, 600,
      [const LatLng(13.00, 80.00), const LatLng(13.004, 80.004), const LatLng(13.01, 80.01)]);
  final longRoute = _route('Long', 7000, 800, [const LatLng(13.00, 80.00), const LatLng(13.20, 80.20)]);

  test('routes with no incidents are ranked by distance and time', () {
    final scored = scoreRoutes([longRoute, shortRoute], 'balanced', const []);
    expect(scored.first.routeLabel, 'Short');
    expect(scored.every((r) => !r.isUnsafe), isTrue);
  });

  test('an incident within ~500 m marks the route unsafe and adds a 0.4 penalty', () {
    const incident = Incident(lat: 13.005, lng: 80.005, type: 'Harassment');
    final scored = scoreRoutes([shortRoute, longRoute], 'balanced', const [incident]);

    final short = scored.firstWhere((r) => r.routeLabel == 'Short');
    expect(short.isUnsafe, isTrue);
    expect(short.unsafeReason, '1 Incident');
    expect(short.safetyDetail, contains('Harassment'));
    expect(short.score, closeTo(0.4, 1e-9)); // best distance/time (0) + incident penalty

    final long = scored.firstWhere((r) => r.routeLabel == 'Long');
    expect(long.isUnsafe, isFalse);
  });

  test('an incident far from the route is ignored', () {
    const incident = Incident(lat: 14.0, lng: 81.0);
    final scored = scoreRoutes([shortRoute], 'fastest', const [incident]);
    expect(scored.single.isUnsafe, isFalse);
  });
}
