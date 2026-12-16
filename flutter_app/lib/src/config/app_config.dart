/// The two builds of the app: `next` («ذكي تيم — تجريبي») installs BESIDE the real app under its own id until the owner switches (F7); `prod` is the real one.
enum Flavor { next, prod }

/// What a build knows about itself: its flavour and the one address it talks to. The address is the site's (https), or a local copy for development
/// (`--dart-define=BASE_URL=http://10.0.2.2:3000`). It never carries a path, a query or a trailing slash.
class AppConfig {
  const AppConfig({required this.flavor, required this.baseUrl});

  static const String defaultBaseUrl = 'https://workspace.zakiai.io';

  /// Where the signed releases are published (the release `flutter-latest` of the repository, which the apps read `latest.json` and their file from).
  /// `--dart-define=UPDATE_FEED=…` points a build elsewhere (a test copy).
  /// The thumbprint of the certificate that signs the Windows installer, written into the Windows build by the release workflow from the very certificate it
  /// signs with (`--dart-define=WINDOWS_SIGNER_THUMBPRINT=…`). Empty (a build with no certificate): the program never installs an update by itself.
  static const String windowsSigner = String.fromEnvironment('WINDOWS_SIGNER_THUMBPRINT');

  static const String updateFeed = String.fromEnvironment('UPDATE_FEED', defaultValue: 'https://github.com/iahmed30004000-wq/zaki-workspace/releases/download/flutter-latest');

  final Flavor flavor;
  final String baseUrl;

  bool get isNext => flavor == Flavor.next;

  /// The origin the site's guard wants on every write (`Origin: <baseUrl>`): the app says it comes from the site itself, as the website's own pages do.
  String get origin => baseUrl;

  static AppConfig forFlavor(Flavor flavor, {String? baseUrl}) => AppConfig(flavor: flavor, baseUrl: normalizeBase(baseUrl ?? defaultBaseUrl));

  /// `https://host/` → `https://host`; anything that is not an http(s) address with a host is refused.
  static String normalizeBase(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !(uri.scheme == 'https' || uri.scheme == 'http') || uri.host.isEmpty) {
      throw ArgumentError.value(raw, 'baseUrl', 'must be an http(s) address');
    }
    return '${uri.scheme}://${uri.authority}';
  }
}
