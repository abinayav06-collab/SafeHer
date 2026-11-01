/// Supabase project settings. The anon key is a public key (safe to ship in the app);
/// access is controlled by the Row Level Security policies in supabase/schema.sql.
const String kSupabaseUrl = 'https://tnnviuejaxyyaitbvujo.supabase.co';
const String kSupabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRubnZpdWVqYXh5eWFpdGJ2dWpvIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTMyNDc0NzgsImV4cCI6MjEwODgyMzQ3OH0.USMu3rdRLttasEVrWSFq5Es9xmMgKti77AFEJu_g2Rk';

/// Table and column names (must match supabase/schema.sql).
const String kReportTable = 'Report';
const String kIncidentTypeColumn = 'incident_type';

/// Where the map opens before a location is known (Chennai).
const double kDefaultLat = 13.0827;
const double kDefaultLng = 80.2707;

/// Shake detection: 3.5 g, expressed in m/s^2 because sensors_plus reports m/s^2.
const double kShakeThreshold = 3.5 * 9.80665;
const Duration kShakeCooldown = Duration(seconds: 5);
