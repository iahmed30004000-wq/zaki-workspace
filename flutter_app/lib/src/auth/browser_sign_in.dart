import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../net/api_result.dart';
import '../providers.dart';

/// How a «ادخل من المتصفح» ended.
enum BrowserSignInEnd { signedIn, denied, timedOut, noBrowser, failed, cancelled }

/// The program's side of «ادخل من المتصفح» (the way Slack and VS Code sign in): the person signs in on the SITE, in their own browser, and the site hands the
/// program a one-time code at a loopback address (RFC 8252) that only this machine can reach. PKCE (RFC 7636) ties the code to this program: the browser
/// only ever sees the CHALLENGE, the program shows the VERIFIER to the site when it trades the code for its session, so a code that leaks is useless to
/// anybody else. Nothing is typed into the program, and nothing is kept but the site's own session cookie (the secure storage: Windows' own vault).
class BrowserSignIn {
  BrowserSignIn({
    required this.api,
    required this.baseUrl,
    required this.openBrowser,
    Random? random,
    this.wait = const Duration(minutes: 5),
  }) : _random = random ?? Random.secure();

  final WorkspaceApiCalls api;
  final String baseUrl;

  /// Opens an address in the default browser; false when it could not.
  final Future<bool> Function(String url) openBrowser;
  final Random _random;

  /// The longest the program waits for the person to come back (the site's code lives as long).
  final Duration wait;

  HttpServer? _server;
  Completer<BrowserSignInEnd>? _done;

  String _token(int bytes) => base64Url.encode(List<int>.generate(bytes, (_) => _random.nextInt(256))).replaceAll('=', '');

  /// The challenge the site is given for a verifier: base64url(SHA-256(verifier)), no padding.
  static String challengeOf(String verifier) => base64Url.encode(sha256.convert(ascii.encode(verifier)).bytes).replaceAll('=', '');

  /// Starts and waits. Never throws. Only one at a time: a second call ends the first.
  Future<BrowserSignInEnd> run() async {
    cancel();
    final done = Completer<BrowserSignInEnd>();
    _done = done;
    final verifier = _token(32);
    final state = _token(24);
    HttpServer server;
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    } catch (_) {
      return BrowserSignInEnd.failed;
    }
    _server = server;
    final redirect = 'http://127.0.0.1:${server.port}/callback';
    server.listen((request) => unawaited(_serve(request, server, redirect, verifier, state, done)), onError: (_) {});
    final url = Uri.parse(baseUrl).replace(
      path: '/app-sign-in',
      queryParameters: <String, String>{'challenge': challengeOf(verifier), 'redirect': redirect, 'state': state, 'client': 'windows'},
    );
    bool opened = false;
    try {
      opened = await openBrowser(url.toString());
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      _finish(done, BrowserSignInEnd.noBrowser);
    }
    final timer = Timer(wait, () => _finish(done, BrowserSignInEnd.timedOut));
    final end = await done.future;
    timer.cancel();
    await _close(server);
    return end;
  }

  /// Ends the wait from this side (the person pressed «إلغاء», or signed in the old way).
  void cancel() {
    final done = _done;
    if (done != null) _finish(done, BrowserSignInEnd.cancelled);
  }

  void _finish(Completer<BrowserSignInEnd> done, BrowserSignInEnd end) {
    if (!done.isCompleted) done.complete(end);
  }

  Future<void> _close(HttpServer server) async {
    if (identical(_server, server)) _server = null;
    try {
      await server.close(force: true);
    } catch (_) {}
  }

  Future<void> _serve(HttpRequest request, HttpServer server, String redirect, String verifier, String state, Completer<BrowserSignInEnd> done) async {
    final response = request.response;
    try {
      final port = server.port;
      final hostOk = request.headers.host == '127.0.0.1' && request.headers.port == port;
      final q = request.uri.queryParameters;
      // only OUR address, OUR path, OUR state: anything else (a stray page, a web page guessing the port) gets nothing and changes nothing
      if (!hostOk || request.method != 'GET' || request.uri.path != '/callback' || q['state'] != state) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final denied = q['error'] != null;
      final code = q['code'];
      if (!denied && (code == null || code.isEmpty)) {
        response.statusCode = HttpStatus.badRequest;
        await response.close();
        return;
      }
      await _page(response, tr(denied ? 'appsignin.denied' : 'appsignin.done'));
      if (denied) {
        _finish(done, BrowserSignInEnd.denied);
        return;
      }
      final r = await api.exchange(<String, Object?>{'code': code, 'verifier': verifier, 'redirect': redirect});
      _finish(done, r is Ok<Map<String, dynamic>> ? BrowserSignInEnd.signedIn : BrowserSignInEnd.failed);
    } catch (_) {
      try {
        await response.close();
      } catch (_) {}
    }
  }

  /// The one page the browser lands on: a sentence, from the app's own words.
  Future<void> _page(HttpResponse response, String text) async {
    final safe = const HtmlEscape().convert(text);
    response.headers
      ..contentType = ContentType('text', 'html', charset: 'utf-8')
      ..set('Cache-Control', 'no-store')
      ..set('Referrer-Policy', 'no-referrer')
      ..set('Content-Security-Policy', "default-src 'none'; style-src 'unsafe-inline'");
    response.write('<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        '<style>body{font:20px system-ui,sans-serif;display:flex;min-height:100vh;align-items:center;justify-content:center;margin:0;padding:24px;text-align:center}</style>'
        '</head><body><p>$safe</p></body></html>');
    await response.close();
  }
}

/// What the program needs of the site, so a test can stand in: the trade of the code for the session (the cookie arrives with the answer).
abstract class WorkspaceApiCalls {
  Future<ApiResult<Map<String, dynamic>>> exchange(Map<String, Object?> body);
}

/// The real one: `POST /api/auth/app-sign-in/exchange` through the app's own client (its cookie jar keeps the session).
class SiteApiCalls implements WorkspaceApiCalls {
  SiteApiCalls(this._ref);
  final Ref _ref;

  @override
  Future<ApiResult<Map<String, dynamic>>> exchange(Map<String, Object?> body) => _ref.read(workspaceApiProvider).sendJson('POST', '/api/auth/app-sign-in/exchange', body: body);
}

/// Opens an address in the default browser, the way Windows opens a link (`rundll32 url.dll,FileProtocolHandler`: no shell, so nothing in the address is read as a command).
Future<bool> openInDefaultBrowser(String url) async {
  if (!Platform.isWindows) return false;
  final uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https' && !(uri.scheme == 'http' && uri.host == 'localhost')) return false;
  try {
    return (await Process.run('rundll32', <String>['url.dll,FileProtocolHandler', url])).exitCode == 0;
  } catch (_) {
    return false;
  }
}
