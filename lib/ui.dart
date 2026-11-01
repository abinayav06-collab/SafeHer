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
