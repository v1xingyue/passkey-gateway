import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'passkey_provider.dart';

class PasskeySupportStatus {
  const PasskeySupportStatus({
    this.nativeSupported,
    this.polyfillActive = false,
    this.forced = false,
    this.origin = '',
  });

  final bool? nativeSupported;
  final bool polyfillActive;
  final bool forced;
  final String origin;

  String get label {
    if (nativeSupported == null) return 'Detecting...';
    if (polyfillActive) {
      return forced ? 'Polyfill (Forced)' : 'Polyfill Active';
    }
    return 'Native WebAuthn';
  }
}

/// Bridges WebView `PublicKeyCredential` polyfill calls to Dart [PasskeyProvider].
class PasskeyBridge {
  PasskeyBridge({PasskeyProvider? provider})
      : _provider = provider ?? SoftwarePasskeyProvider();

  final PasskeyProvider _provider;
  final ValueNotifier<PasskeySupportStatus> status =
      ValueNotifier<PasskeySupportStatus>(const PasskeySupportStatus());

  static Future<String> loadPolyfillScript({bool forcePolyfill = false}) async {
    final script = await rootBundle.loadString('assets/js/passkey_polyfill.js');
    if (!forcePolyfill) {
      return script;
    }
    return 'window.__passkeyGatewayForcePolyfill = true;\n$script';
  }

  void attach(InAppWebViewController controller) {
    controller.addJavaScriptHandler(
      handlerName: 'passkeySupportReport',
      callback: (args) {
        if (args.isNotEmpty && args.first is Map) {
          final data = (args.first as Map).cast<String, dynamic>();
          status.value = PasskeySupportStatus(
            nativeSupported: data['nativeSupported'] as bool?,
            polyfillActive: (data['polyfillActive'] as bool?) ?? false,
            forced: (data['forced'] as bool?) ?? false,
            origin: (data['origin'] as String?) ?? '',
          );
        }
        return <String, dynamic>{'ok': true};
      },
    );

    controller.addJavaScriptHandler(
      handlerName: 'passkeyIsUVPAA',
      callback: (args) async {
        final payload = _firstMap(args);
        final origin = (payload['origin'] as String?) ?? '';
        return _provider.isUserVerifyingPlatformAuthenticatorAvailable(origin);
      },
    );

    controller.addJavaScriptHandler(
      handlerName: 'passkeyCreate',
      callback: (args) async {
        final payload = _firstMap(args);
        return _provider.createCredential(payload);
      },
    );

    controller.addJavaScriptHandler(
      handlerName: 'passkeyGet',
      callback: (args) async {
        final payload = _firstMap(args);
        return _provider.getCredential(payload);
      },
    );
  }

  Map<String, dynamic> _firstMap(List<dynamic> args) {
    if (args.isNotEmpty && args.first is Map) {
      return (args.first as Map).cast<String, dynamic>();
    }
    return <String, dynamic>{};
  }

  void dispose() {
    status.dispose();
  }
}
