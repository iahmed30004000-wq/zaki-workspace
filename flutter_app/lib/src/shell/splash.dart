import 'package:material_ui/material_ui.dart';

/// Shown until the session is read from the phone (a moment).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: CircularProgressIndicator(key: Key('splash'))));
}
