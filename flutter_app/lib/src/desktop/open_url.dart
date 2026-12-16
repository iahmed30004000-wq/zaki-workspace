import 'dart:io' show Platform, Process;

/// Opens an address in the default browser, the way Windows opens a link (`rundll32 url.dll,FileProtocolHandler`: no shell, so nothing in the address is read as a command).
/// Only https (and http on this machine). False when it could not, or off Windows.
Future<bool> openInBrowser(String url) async {
  if (!Platform.isWindows) return false;
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'https' && !(uri.scheme == 'http' && uri.host == 'localhost'))) return false;
  try {
    return (await Process.run('rundll32', <String>['url.dll,FileProtocolHandler', url])).exitCode == 0;
  } catch (_) {
    return false;
  }
}
