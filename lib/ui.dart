import 'dart:async';

import 'package:flutter/material.dart';

/// Used to show dialogs from places that have no BuildContext (e.g. the shake listener).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const Color kBlue = Color(0xFF007AFF);
const Color kGreen = Color(0xFF34C759);
const Color kRed = Color(0xFFFF3B30);
const Color kOrange = Color(0xFFFF9500);
const Color kPurple = Color(0xFFAF52DE);
const Color kTeal = Color(0xFF5AC8FA);
const Color kGrey = Color(0xFF8E8E93);

/// Route line colours, by position in the result list.
const List<Color> kRouteColors = [kGreen, kBlue, kOrange, kPurple, kTeal];

/// Light/dark colours used across the app.
class Palette {
  final bool dark;
  const Palette._(this.dark);

  static Palette of(BuildContext context) =>
      Palette._(Theme.of(context).brightness == Brightness.dark);

  Color get background => dark ? const Color(0xFF121212) : Colors.white;
  Color get panel => dark ? const Color(0xFF1C1C1E) : const Color(0xF7F9F9F9);
  Color get card => dark ? const Color(0xFF2C2C2E) : Colors.white;
  Color get field => dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
  Color get text => dark ? Colors.white : const Color(0xFF1C1C1E);
  Color get subtext => dark ? const Color(0xFFA1A1AA) : kGrey;
  Color get border => dark ? const Color(0xFF38383A) : const Color(0x1F3C3C43);
  Color get navBar => dark ? const Color(0xFF1E1E1E) : Colors.white;
  Color get navBorder => dark ? const Color(0xFF333333) : const Color(0xFFE5E5EA);
  Color get navInactive => dark ? const Color(0xFF555555) : kGrey;
}

/// Simple title + message dialog (replacement for React Native's Alert.alert).
Future<void> showAlert(String title, String message, {BuildContext? context}) {
  final ctx = context ?? navigatorKey.currentContext;
  if (ctx == null) return Future.value();
  return showDialog<void>(
    context: ctx,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('OK'))],
    ),
  );
}

/// SOS countdown: gives the user [seconds] to cancel a false alarm before the message is sent.
/// Returns true to send (countdown finished or "Send now"), false if the user cancelled.
Future<bool> showSosCountdown({int seconds = 3}) async {
  final ctx = navigatorKey.currentContext;
  if (ctx == null) return true; // can't ask, so err on the side of sending
  final result = await showDialog<bool>(
    context: ctx,
    barrierDismissible: false,
    builder: (_) => _SosCountdownDialog(seconds: seconds),
  );
  return result ?? false;
}

class _SosCountdownDialog extends StatefulWidget {
  final int seconds;
  const _SosCountdownDialog({required this.seconds});

  @override
  State<_SosCountdownDialog> createState() => _SosCountdownDialogState();
}

class _SosCountdownDialogState extends State<_SosCountdownDialog> {
  late int _remaining = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_remaining <= 1) {
        t.cancel();
        Navigator.of(context).pop(true);
      } else {
        setState(() => _remaining--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Row(children: [
          Icon(Icons.warning, color: kRed),
          SizedBox(width: 8),
          Text('SOS triggered', style: TextStyle(color: kRed, fontWeight: FontWeight.w700)),
        ]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$_remaining',
                style: const TextStyle(fontSize: 64, fontWeight: FontWeight.bold, color: kRed)),
            const SizedBox(height: 8),
            const Text(
              'Your emergency message will be sent automatically.\nPress Cancel if this is a false alarm.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Send now'),
          ),
        ],
      ),
    );
  }
}
