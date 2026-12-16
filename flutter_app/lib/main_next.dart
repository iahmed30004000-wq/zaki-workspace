import 'src/bootstrap.dart';
import 'src/config/app_config.dart';

/// «زاكي — تجريبي»: the new app, installed beside the real one under its own id until the owner switches (F7).
Future<void> main(List<String> args) => bootstrap(Flavor.next, args: args);
