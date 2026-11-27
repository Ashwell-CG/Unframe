import 'package:material_ui/material_ui.dart';

import 'app_shell.dart';
import 'theme.dart';

class UnframeApp extends StatelessWidget {
  const UnframeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Unframe',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    // Editing tools read best on a dark workspace; users can still follow
    // the system theme later via a setting (backlog).
    themeMode: ThemeMode.dark,
    home: const AppShell(),
  );
}
