import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'location_helper.dart';
import 'ui.dart';

/// Shake-to-SOS: shaking the phone opens the SMS app with a pre-filled
/// emergency message (name + live location) to the saved emergency contact.
/// The user still presses send.
class SosService {
  StreamSubscription<AccelerometerEvent>? _subscription;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isTriggering = false;

  void start() {
    if (kIsWeb || _subscription != null) return; // no motion sensor in browsers
    _subscription = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen(
      (e) {
        final magnitude = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
        if (magnitude <= kShakeThreshold) return;
        final now = DateTime.now();
        // Prevent re-triggering within the cooldown
        if (now.difference(_lastShake) > kShakeCooldown && !_isTriggering) {
          _lastShake = now;
          triggerSos();
        }
      },
      onError: (Object e) => debugPrint('Accelerometer unavailable: $e'),
    );
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
  }

  Future<void> triggerSos() async {
    _isTriggering = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getString('sos_enabled') != 'false'; // on by default
      if (!enabled) {
        debugPrint('Shake SOS is disabled in settings');
        return;
      }

      final number = prefs.getString('sos_number') ?? '';
      final userName = (prefs.getString('user_name') ?? '').isNotEmpty
          ? prefs.getString('user_name')!
          : 'Someone';
      if (number.trim().isEmpty) {
        await showAlert('SOS Failed', 'No emergency contact set in Profile.');
        return;
      }

      var locationText = 'Unknown location';
      try {
        if (await ensureLocationPermission()) {
          final p = await getCurrentPosition();
          locationText = 'Lat: ${p.latitude}, Lng: ${p.longitude}\n'
              'https://maps.google.com/?q=${p.latitude},${p.longitude}';
        }
      } catch (e) {
        debugPrint('Location for SOS failed: $e');
      }

      final message = '🚨 EMERGENCY! 🚨\n$userName needs help immediately!\n\n'
          'Location:\n$locationText\n\nThis is an automated SOS message from SafeHer.';

      // Opens the phone's SMS composer; the user presses send.
      final clean = number.replaceAll(RegExp(r'\s'), '');
      final separator = defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?';
      final uri = Uri.parse('sms:$clean${separator}body=${Uri.encodeComponent(message)}');
      final opened = await launchUrl(uri);
      if (!opened) {
        await showAlert('SMS Unavailable', 'This device cannot send SMS messages.');
      }
    } catch (e) {
      debugPrint('SOS trigger error: $e');
      await showAlert('Error', 'Failed to trigger SOS.');
    } finally {
      _isTriggering = false;
    }
  }
}
