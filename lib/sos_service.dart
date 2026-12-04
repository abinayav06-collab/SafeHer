import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';
import 'location_helper.dart';
import 'ui.dart';

/// Shake-to-SOS: shaking the phone starts a 3-second countdown (cancel it for a false alarm).
/// When it ends, an emergency SMS (name + live location) is sent automatically to the saved
/// emergency contact. If the SMS permission is missing, the default Messages app is opened
/// with the text pre-filled instead.
class SosService {
  static const _sms = MethodChannel('com.safeher.safeher/sms');
  static const _countdownSeconds = 3;

  StreamSubscription<AccelerometerEvent>? _subscription;
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isTriggering = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void start() {
    if (kIsWeb || _subscription != null) return; // no motion sensor in browsers
    if (_isAndroid) _requestSmsPermission(); // ask once up front so the SOS can send instantly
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

  Future<bool> _requestSmsPermission() async {
    try {
      return await _sms.invokeMethod<bool>('requestSmsPermission') ?? false;
    } catch (e) {
      debugPrint('SMS permission request failed: $e');
      return false;
    }
  }

  Future<String> _locationText() async {
    try {
      if (!await ensureLocationPermission()) {
        return 'Unknown location (location permission denied or GPS is off)';
      }
      final p = await getBestEffortPosition();
      if (p == null) return 'Unknown location (could not get a GPS fix)';
      return 'Lat: ${p.latitude}, Lng: ${p.longitude}\n'
          'https://maps.google.com/?q=${p.latitude},${p.longitude}';
    } catch (e) {
      debugPrint('Location for SOS failed: $e');
      return 'Unknown location';
    }
  }

  Future<void> triggerSos() async {
    if (_isTriggering) return;
    _isTriggering = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final enabled = prefs.getString('sos_enabled') != 'false'; // on by default
      if (!enabled) {
        debugPrint('Shake SOS is disabled in settings');
        return;
      }

      final number = (prefs.getString('sos_number') ?? '').replaceAll(RegExp(r'\s'), '');
      final userName = (prefs.getString('user_name') ?? '').isNotEmpty
          ? prefs.getString('user_name')!
          : 'Someone';
      if (number.isEmpty) {
        await showAlert('SOS Failed', 'No emergency contact set in Profile.');
        return;
      }

      // Look up the location while the countdown is running.
      final locationFuture = _locationText();

      // 3 seconds to cancel a false alarm.
      final send = await showSosCountdown(seconds: _countdownSeconds);
      if (!send) {
        debugPrint('SOS cancelled by user');
        return;
      }

      final locationText = await locationFuture;
      final message = '🚨 EMERGENCY! 🚨\n$userName needs help immediately!\n\n'
          'Location:\n$locationText\n\nThis is an automated SOS message from SafeHer.';

      if (_isAndroid) {
        await _sendOnAndroid(number, message);
      } else {
        await _openComposerFallback(number, message);
      }
    } catch (e) {
      debugPrint('SOS trigger error: $e');
      await showAlert('Error', 'Failed to trigger SOS.');
    } finally {
      _isTriggering = false;
    }
  }

  Future<void> _sendOnAndroid(String number, String message) async {
    // 1) Send directly (no extra taps).
    if (await _requestSmsPermission()) {
      try {
        await _sms.invokeMethod('sendSms', {'number': number, 'message': message});
        await showAlert('SOS Sent', 'Emergency message sent to $number.');
        return;
      } catch (e) {
        debugPrint('Direct SMS failed: $e');
      }
    }
    // 2) Fall back to the default Messages app (never shows an "Open with" chooser).
    try {
      await _sms.invokeMethod('openComposer', {'number': number, 'message': message});
    } catch (e) {
      debugPrint('Composer failed: $e');
      await _openComposerFallback(number, message);
    }
  }

  Future<void> _openComposerFallback(String number, String message) async {
    final separator = defaultTargetPlatform == TargetPlatform.iOS ? '&' : '?';
    final uri = Uri.parse('sms:$number${separator}body=${Uri.encodeComponent(message)}');
    final opened = await launchUrl(uri);
    if (!opened) {
      await showAlert('SMS Unavailable', 'This device cannot send SMS messages.');
    }
  }
}
