import 'package:flutter_test/flutter_test.dart';
import 'package:zaki_workspace/src/config/app_config.dart';
import 'package:zaki_workspace/src/i18n/i18n.dart';
import 'package:zaki_workspace/src/net/api_result.dart';
import 'package:zaki_workspace/src/net/http_workspace_api.dart';

void main() {
  group('the address', () {
    test('is the real site by default, with no trailing slash, path or query', () {
      expect(AppConfig.forFlavor(Flavor.prod).baseUrl, 'https://workspace.zakiai.io');
      expect(AppConfig.normalizeBase('https://workspace.zakiai.io/'), 'https://workspace.zakiai.io');
      expect(AppConfig.normalizeBase('http://10.0.2.2:3000/api?x=1'), 'http://10.0.2.2:3000');
    });
    test('refuses anything that is not an http(s) address with a host', () {
      for (final bad in ['', 'workspace.zakiai.io', 'ftp://x.io', 'https://', 'javascript:alert(1)']) {
        expect(() => AppConfig.normalizeBase(bad), throwsArgumentError, reason: bad);
      }
    });
    test('next is the experimental build, prod the real one', () {
      expect(AppConfig.forFlavor(Flavor.next).isNext, isTrue);
      expect(AppConfig.forFlavor(Flavor.prod).isNext, isFalse);
    });
  });

  group('the headers of every request', () {
    test('say the request comes from the site itself, in Arabic, from the app', () {
      final h = appHeaders(AppConfig.forFlavor(Flavor.prod), userAgentOf('5.0.0', 'android'));
      expect(h['Origin'], 'https://workspace.zakiai.io');
      expect(h['Accept-Language'], 'ar');
      expect(h['User-Agent'], 'ZakiApp/5.0.0 (Flutter; android)');
    });
  });

  group('what the server says when it refuses', () {
    test('the precise key wins over the kind, and the kind over the status', () {
      expect(failureOf(401, '{"error":"auth.required"}').message, tr('auth.required'));
      expect(failureOf(401, '{"error":"auth.required"}').signedOut, isTrue);
      expect(failureOf(403, '{"error":"forbidden","message":"auth.onboarding_required"}').onboardingOwed, isTrue);
      expect(failureOf(403, '{"error":"forbidden","message":"auth.onboarding_required"}').message, tr('auth.onboarding_required'));
      expect(failureOf(400, '{"error":"validation.failed","message":"validation.failed","details":[{"path":"newPassword","message":"password.min8"}]}').message, tr('password.min8'));
      expect(failureOf(401, '{"error":"invalid_credentials"}').message, tr('invalid_credentials'));
    });
    test('a message with spaces is text, not a key, and is never shown as a sentence', () {
      final f = failureOf(500, '{"error":"internal","message":"boom with secret"}');
      expect(f.message, tr('appshell.net.server_error'));
      expect(f.key, 'internal');
    });
    test('an unreadable or empty body falls back to the status', () {
      expect(failureOf(404, 'not json').message, tr('appshell.net.not_found'));
      expect(failureOf(409, null).message, tr('appshell.net.conflict'));
      expect(failureOf(429, '').message, tr('auth.too_many_attempts'));
      expect(failureOf(503, '<html>').message, tr('appshell.net.server_error'));
      expect(failureOf(418, '').message, tr('appshell.net.status', {'status': 418}));
    });
  });
}
