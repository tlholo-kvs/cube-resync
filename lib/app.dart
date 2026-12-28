import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/tutorial/presentation/tutorial_screen.dart';

/// Root Material 3 application widget for CubeResync.
class CubeResyncApp extends StatelessWidget {
  const CubeResyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CubeResync',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const TutorialScreen(),
    );
  }
}
