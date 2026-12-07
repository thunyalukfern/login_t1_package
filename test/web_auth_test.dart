import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:login_t1_package/login_t1_package.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter_web_auth_2');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<String?> authenticate({String? scheme}) => LoginT1Service.webAuthT1(
    authorizationUrl: 'https://example.com/authorize',
    redirectUri: 'my-app://callback',
    callbackUrlScheme: scheme,
    options: const FlutterWebAuth2Options(preferEphemeral: true),
  );

  test(
    'uses native authentication without context and forwards configuration',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'authenticate') return null;
        expect(call.arguments['url'], 'https://example.com/authorize');
        expect(call.arguments['callbackUrlScheme'], 'my-app');
        expect(call.arguments['options']['preferEphemeral'], true);
        return 'my-app://callback?code=abc';
      });
      expect(await authenticate(), 'my-app://callback?code=abc');
    },
  );

  test('opens the next native authentication URL sequentially', () async {
    final requestedUrls = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'authenticate') return null;
      final url = call.arguments['url'] as String;
      requestedUrls.add(url);
      return requestedUrls.length == 1
          ? 'my-app://callback?code=login'
          : 'my-app://callback/consent?code=consent';
    });

    final result = await LoginT1Service.webAuthT1(
      authorizationUrl: 'https://example.com/authorize',
      redirectUri: 'my-app://callback',
      onRedirectNextUrl: (url) async {
        return url.contains('code=login')
            ? 'https://example.com/consent'
            : null;
      },
    );

    expect(requestedUrls, [
      'https://example.com/authorize',
      'https://example.com/consent',
    ]);
    expect(result, 'my-app://callback/consent?code=consent');
  });

  test('retries when the iOS root view controller is not ready', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var attempts = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'authenticate') return null;
      attempts++;
      if (attempts == 1) {
        throw PlatformException(code: 'ACQUIRE_ROOT_VIEW_CONTROLLER_FAILED');
      }
      return 'my-app://callback?code=abc';
    });

    expect(await authenticate(), 'my-app://callback?code=abc');
    expect(attempts, 2);
  });

  test('cancellation returns null', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'authenticate') {
        throw PlatformException(code: 'CANCELED');
      }
      return null;
    });
    expect(await authenticate(), isNull);
  });

  test('other platform failures propagate', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'authenticate') {
        throw PlatformException(code: 'FAILED');
      }
      return null;
    });
    await expectLater(authenticate(), throwsA(isA<PlatformException>()));
  });

  test('invalid scheme is rejected', () async {
    await expectLater(authenticate(scheme: 'bad_scheme'), throwsArgumentError);
  });
}
