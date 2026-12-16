import 'src/bootstrap.dart';
import 'src/config/app_config.dart';

/// The default entry point is the real app. The experimental build has its own: `lib/main_next.dart` (`flutter run --flavor next -t lib/main_next.dart`).
Future<void> main(List<String> args) => bootstrap(Flavor.prod, args: args);
