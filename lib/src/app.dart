import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'ui/home/home_screen.dart';

class StumpbookApp extends StatelessWidget {
  const StumpbookApp({
    super.key,
    required this.state,
    required this.services,
    this.home,
    this.themeMode = ThemeMode.system,
  });

  final AppState state;
  final AppServices services;

  /// Overrides the first screen (used by tests and screenshots).
  final Widget? home;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: state),
        Provider<AppServices>.value(value: services),
      ],
      child: MaterialApp(
        title: 'Stumpbook',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        home: home ?? const HomeScreen(),
      ),
    );
  }
}
