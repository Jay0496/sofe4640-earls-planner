import 'package:material_ui/material_ui.dart';
import 'screens/planner_screen.dart';
import 'theme/earls_theme.dart';

void main() {
  runApp(const EarlsOrderApp());
}

/// Root widget configuring the Earls app title and editorial theme.
class EarlsOrderApp extends StatelessWidget {
  const EarlsOrderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Earls',
      debugShowCheckedModeBanner: false,
      theme: EarlsTheme.buildThemeData(),
      home: const PlannerScreen(),
    );
  }
}