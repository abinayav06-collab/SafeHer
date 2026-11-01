# SafeHer

A women's safety app built with Flutter. Plan routes that avoid reported incidents, report
incidents for others, find nearby hospitals and pharmacies, and send an SOS by shaking the phone.

## Features
- **Safe routes:** up to 3 driving routes (OSRM), each scored on distance, time and reported
  incidents within ~500 m. If every route is unsafe, a safe detour is generated.
- **Report incidents:** saved to Supabase and used in route scoring and incident warnings.
- **Nearby help:** hospitals, clinics and pharmacies within 10 km (OpenStreetMap Overpass).
- **Shake-to-SOS:** opens the SMS app with your name and live location for your emergency contact.
- **Live Share:** share your current location link.
- Map styles (standard, satellite, terrain, dark) and a dark mode.

## Setup
1. **Supabase:** in your project's SQL Editor run `supabase/schema.sql`
   (optionally `supabase/sample_data.sql` for 100 test incidents around Tamil Nadu).
2. The project URL and public anon key are in `lib/config.dart`.
3. Install packages: `flutter pub get`

## Run
```bash
flutter run                 # on a connected Android phone or emulator
flutter run -d chrome       # in the browser (no shake/SMS)
```
Android builds need the SDK licences accepted once: `flutter doctor --android-licenses`.

## Tests
```bash
flutter analyze
flutter test
```

## Structure
| Path | What it does |
|---|---|
| `lib/route_service.dart` | Search, routing, safety scoring, detours, nearby places, incidents |
| `lib/map_screen.dart` | Map tab logic |
| `lib/widgets/` | Map, control panel, search box, route cards |
| `lib/form_screen.dart` | Incident report form |
| `lib/profile_screen.dart` | Profile, SOS contact, dark mode |
| `lib/sos_service.dart` | Shake detection and SOS message |
| `supabase/` | Database schema and sample data |
