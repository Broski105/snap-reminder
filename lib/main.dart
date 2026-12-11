import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';
import 'ui/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr');
  await initializeDateFormatting('en');
  final app = AppState();
  await app.init();
  runApp(ChangeNotifierProvider.value(value: app, child: const SnapReminderApp()));
}

class SnapReminderApp extends StatelessWidget {
  const SnapReminderApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MaterialApp(
      title: 'Snap Reminder',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: Locale(app.lang),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: app.onboarded ? const HomeScreen() : const WelcomeScreen(),
    );
  }
}
