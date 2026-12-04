import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Asks for location permission if needed. Returns false when location can't be used.
Future<bool> ensureLocationPermission() async {
  if (!await Geolocator.isLocationServiceEnabled()) return false;
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  return permission == LocationPermission.always || permission == LocationPermission.whileInUse;
}

Future<Position> getCurrentPosition({LocationAccuracy accuracy = LocationAccuracy.high}) {
  return Geolocator.getCurrentPosition(
    locationSettings: LocationSettings(accuracy: accuracy, timeLimit: const Duration(seconds: 20)),
  );
}

/// Best-effort position for SOS: a fresh balanced fix (uses network/Wi-Fi, so it works
/// indoors), falling back to the last known fix. Returns null only if neither exists.
Future<Position?> getBestEffortPosition() async {
  try {
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
  } catch (_) {}
  try {
    return await Geolocator.getLastKnownPosition();
  } catch (_) {}
  return null;
}

/// Quick position: last known fix if there is one, otherwise a fast low-accuracy fix.
Future<LatLng> getQuickPosition() async {
  Position? position;
  try {
    position = await Geolocator.getLastKnownPosition(); // not supported on web
  } catch (_) {}
  position ??= await getCurrentPosition(accuracy: LocationAccuracy.low);
  return LatLng(position.latitude, position.longitude);
}
