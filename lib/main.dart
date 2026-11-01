import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'home_shell.dart';
import 'theme_controller.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // anonKey is the legacy-JWT key name; it still works with this project's anon key.
  // ignore: deprecated_member_use
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
  await themeController.load();
  runApp(const SafeHerApp());
}

class SafeHerApp extends StatelessWidget {
  const SafeHerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) => MaterialApp(
        title: 'SafeHer',
        debugShowCheckedModeBanner: false,
        navigatorKey: navigatorKey,
        themeMode: themeController.isDark ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: kBlue),
          scaffoldBackgroundColor: Colors.white,
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: kBlue, brightness: Brightness.dark),
          scaffoldBackgroundColor: const Color(0xFF121212),
        ),
        home: const HomeShell(),
      ),
    );
  }
}
