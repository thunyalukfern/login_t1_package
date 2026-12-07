# login_t1_package

Authentication uses `flutter_web_auth_2`.

```dart
import 'package:login_t1_package/login_t1_package.dart';

final callbackUrl = await LoginT1Service.webAuthT1(
  authorizationUrl: authorizationUrl,
  redirectUri: 'my-app://callback',
  // Defaults to the scheme from redirectUri.
  callbackUrlScheme: 'my-app',
  options: const FlutterWebAuth2Options(preferEphemeral: true),
);
final code = callbackUrl == null
    ? null
    : Uri.parse(callbackUrl).queryParameters['code'];
```

The service returns the callback URL, or `null` when the user cancels. Other
plugin errors are propagated.

For `T1Widget`, pass the native authentication options through its constructor:

```dart
T1Widget(
  controller: controller,
  widgetPath: widgetPath,
  clientId: clientId,
  redirectUri: 'my-app://callback',
  callbackUrlScheme: 'my-app',
  authOptions: const FlutterWebAuth2Options(preferEphemeral: true),
  onAuthorizationCode: onAuthorizationCode,
  onTokenExpired: onTokenExpired,
)
```

The identity provider must allow the chosen redirect URI. Configure the consuming
app for [flutter_web_auth_2](https://pub.dev/packages/flutter_web_auth_2#setup).
For a custom scheme on Android, add this activity inside `<application>` in
`android/app/src/main/AndroidManifest.xml` (replace `my-app` with your scheme):

```xml
<activity
    android:name="com.linusu.flutter_web_auth_2.CallbackActivity"
    android:exported="true"
    android:taskAffinity="">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data android:scheme="my-app" />
    </intent-filter>
</activity>
```

For HTTPS callbacks, configure verified app/universal links and supply
`FlutterWebAuth2Options(httpsHost: 'your-host', httpsPath: '/callback')`.
Web requires a callback HTML page; desktop has additional setup. Follow the
plugin's setup guide for each target platform. The embedded `T1Widget` still
uses a WebView to render its content; only its authentication uses
`flutter_web_auth_2`.
