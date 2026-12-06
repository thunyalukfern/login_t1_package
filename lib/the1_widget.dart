import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:login_t1_package/login_t1_package.dart';
import 'package:login_t1_package/t1_widget_controller.dart';

class T1Widget extends StatefulWidget {
  const T1Widget({
    super.key,
    this.clientId,
    this.redirectUri,
    this.scope,
    this.state,
    this.widgetPath,
    this.widgetLang,
    this.loadingWidget,
    this.callbackLoadingWidget,
    this.authProvider = LoginT1AuthProvider.inAppWebView,
    this.callbackUrlScheme,
    this.authOptions = const FlutterWebAuth2Options(),
    this.widgetSize = 140,
    required this.controller,
    required this.onAuthorizationCode,
    required this.onTokenExpired,
    required this.urlIdentityThe1,
  });
  final String? widgetPath;
  final String? clientId;
  final String? redirectUri;
  final String? state;
  final String? scope;
  final String? widgetLang;
  final Widget? loadingWidget;
  final String urlIdentityThe1;

  /// Loading shown on the login screen while [onAuthorizationCode] is running.
  /// Falls back to [loadingWidget].
  final Widget? callbackLoadingWidget;
  final LoginT1AuthProvider authProvider;
  final String? callbackUrlScheme;
  final FlutterWebAuth2Options authOptions;
  final double widgetSize;
  final T1WidgetController controller;
  final Future<void> Function(String code, String consentUrl)
  onAuthorizationCode;
  final Future<void> Function() onTokenExpired;

  @override
  State<T1Widget> createState() => _T1WidgetState();
}

class _T1WidgetState extends State<T1Widget> {
  InAppWebViewController? webViewController;
  String? pendingAccessToken;
  late double _webviewBoxHeight;
  bool _isSdkReady = false;
  bool _pageLoaded = false;

  @override
  void initState() {
    super.initState();
    _webviewBoxHeight = widget.widgetSize;
    widget.controller.attach(setAccessToken: setAccessTokenToT1Widget);
  }

  @override
  void didUpdateWidget(covariant T1Widget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.widgetSize != widget.widgetSize) {
      _webviewBoxHeight = widget.widgetSize;
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.detach();
      widget.controller.attach(setAccessToken: setAccessTokenToT1Widget);
    }
  }

  @override
  void dispose() {
    widget.controller.detach();
    webViewController = null;
    super.dispose();
  }

  Future<void> authenticate(String url) async {
    try {
      if (widget.authProvider == LoginT1AuthProvider.flutterWebAuth2 ||
          [
            TargetPlatform.iOS,
            TargetPlatform.macOS,
            TargetPlatform.android,
          ].contains(defaultTargetPlatform)) {
        final result = await LoginT1Service.webAuthT1(
          authorizationUrl: url,
          redirectUri: widget.redirectUri ?? '',
          context: context,
          loadingWidget: widget.loadingWidget,
          callbackLoadingWidget: widget.callbackLoadingWidget,
          authProvider: widget.authProvider,
          callbackUrlScheme: widget.callbackUrlScheme,
          options: widget.authOptions,
          onRedirect: widget.authProvider == LoginT1AuthProvider.inAppWebView
              ? _handleAuthorizationRedirect
              : null,
        );
        if (widget.authProvider == LoginT1AuthProvider.flutterWebAuth2 &&
            result != null) {
          await _handleAuthorizationRedirect(result);
        }
      } else {
        throw Exception("Platform not support!");
      }
    } on PlatformException catch (e) {
      debugPrint('[T1 Widget] authentication failed code=${e.code}');
    } catch (e, ee) {
      debugPrint('[T1 Widget] authentication failed (${e.runtimeType})');
      debugPrint('[T1 Widget] authentication failed (${ee.runtimeType})');
    }
  }

  Future<void> _handleAuthorizationRedirect(String redirectUrl) async {
    final code = Uri.tryParse(redirectUrl)?.queryParameters['code'];
    if (code == null) return;

    final consentUrl = Uri.parse('${widget.urlIdentityThe1}/auth')
        .replace(
          queryParameters: {
            'client_id': widget.clientId ?? '',
            'response_type': 'code',
            'redirect_uri': '${widget.redirectUri ?? ''}/consent',
            'state': code,
            'scope': 'openid offline_access',
            'migrate': 'done',
          },
        )
        .toString();
    await widget.onAuthorizationCode(code, consentUrl);
  }

  Future<void> setAccessTokenToT1Widget(String accessToken) async {
    final controller = webViewController;
    if (controller == null || !_isSdkReady || !_pageLoaded) {
      pendingAccessToken = accessToken;
      return;
    }

    await sendAccessTokenToWebView(
      controller: controller,
      accessToken: accessToken,
    );
  }

  Future<void> sendAccessTokenToWebView({
    required InAppWebViewController controller,
    required String accessToken,
  }) async {
    await controller.evaluateJavascript(
      source: 'T1PSDK.setAccessToken(${jsonEncode(accessToken)})',
    );
  }

  Future<void> _sendPendingAccessToken() async {
    final controller = webViewController;
    final accessToken = pendingAccessToken;

    if (controller == null ||
        accessToken == null ||
        !_isSdkReady ||
        !_pageLoaded) {
      return;
    }

    pendingAccessToken = null;

    await sendAccessTokenToWebView(
      controller: controller,
      accessToken: accessToken,
    );
  }

  Future<void> reloadT1Widget() async {
    await webViewController?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final baseUri = Uri.parse(widget.widgetPath ?? '');
    final widgetUri = baseUri.replace(
      queryParameters: {
        ...baseUri.queryParameters,
        'response_type': 'code',
        if (widget.clientId != null) 'client_id': widget.clientId!,
        if (widget.redirectUri != null) 'redirect_uri': widget.redirectUri!,
        if (widget.scope != null) 'scope': widget.scope!,
        if (widget.widgetLang != null) 'lang': widget.widgetLang!,
        if (widget.state != null) 'state': widget.state!,
      },
    );
    return SizedBox(
      height: _webviewBoxHeight,
      child: InAppWebView(
        // Android injects WebMessageListener objects into subsequent navigations.
        // Delay the first navigation until the listener has been registered.
        initialUrlRequest: defaultTargetPlatform == TargetPlatform.android
            ? null
            : URLRequest(url: WebUri.uri(widgetUri)),
        initialSettings: InAppWebViewSettings(
          transparentBackground: true,
          underPageBackgroundColor: Colors.white,
        ),
        onWebViewCreated: (controller) async {
          webViewController = controller;
          if (defaultTargetPlatform == TargetPlatform.android &&
              !await WebViewFeature.isFeatureSupported(
                WebViewFeature.WEB_MESSAGE_LISTENER,
              )) {
            debugPrint(
              '[T1 Widget] WebMessageListener unsupported; update Android System WebView.',
            );
            return;
          }
          if (!mounted) return;
          await controller.addWebMessageListener(
            WebMessageListener(
              jsObjectName: 't1psdkjs',
              onPostMessage:
                  (message, sourceOrigin, isMainFrame, replyProxy) async {
                    if (!mounted) return;
                    final expectedOrigin = Uri.tryParse(widgetUri.origin);
                    final messageOrigin = Uri.tryParse(sourceOrigin.toString());
                    if (!isMainFrame ||
                        expectedOrigin == null ||
                        messageOrigin == null ||
                        messageOrigin.origin != expectedOrigin.origin ||
                        message == null) {
                      return;
                    }

                    try {
                      final decoded = jsonDecode(message.data.toString());
                      if (decoded is! Map<String, dynamic>) return;
                      final data = decoded['data'];

                      switch (decoded['event']) {
                        case 'ready':
                          _isSdkReady = true;
                          await _sendPendingAccessToken();
                        case 'widget_size_change':
                          if (data is Map) {
                            final height = double.tryParse(
                              data['height'].toString(),
                            );
                            if (height != null &&
                                height.isFinite &&
                                height > 0) {
                              setState(() => _webviewBoxHeight = height);
                            }
                          }
                        case 'redirect_to_sso':
                          if (data is Map && data['url'] is String) {
                            final authUri = Uri.tryParse(data['url'] as String);
                            if (authUri?.scheme == 'https') {
                              await authenticate(authUri.toString());
                            }
                          }
                        case 'token_expired':
                          await widget.onTokenExpired();
                      }
                    } catch (error) {
                      debugPrint('[T1 Widget] invalid message: $error');
                    }
                  },
            ),
          );
          if (!mounted) return;
          if (defaultTargetPlatform == TargetPlatform.android) {
            await controller.loadUrl(
              urlRequest: URLRequest(url: WebUri.uri(widgetUri)),
            );
          }
        },
        onLoadStart: (controller, url) {
          _pageLoaded = false;
          _isSdkReady = false;
        },
        onLoadStop: (controller, url) async {
          await controller.evaluateJavascript(
            source: '''
            document.documentElement.style.backgroundColor = '#FFFFFF';
            document.body.style.backgroundColor = '#FFFFFF';
            document.documentElement.style.colorScheme = 'light';
            ''',
          );
          if (!mounted) return;
          _pageLoaded = true;
          await _sendPendingAccessToken();
        },
        onConsoleMessage: (controller, message) {
          debugPrint(
            '[WEB][${message.messageLevel}] '
            '${message.message}',
          );
        },
      ),
    );
  }
}
