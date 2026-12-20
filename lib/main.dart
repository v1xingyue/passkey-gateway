import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'l10n/app_localizations.dart';
import 'passkey/passkey_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PasskeyGatewayApp());
}

class PasskeyGatewayApp extends StatefulWidget {
  const PasskeyGatewayApp({super.key});

  @override
  State<PasskeyGatewayApp> createState() => _PasskeyGatewayAppState();
}

class _PasskeyGatewayAppState extends State<PasskeyGatewayApp> {
  Locale? _locale;

  void _setLocale(Locale? locale) {
    setState(() {
      _locale = locale;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appTitle,
      locale: _locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.lightBlue),
        useMaterial3: true,
      ),
      home: WebViewGatewayPage(
        currentLocale: _locale,
        onLocaleChanged: _setLocale,
      ),
    );
  }
}

class WebViewGatewayPage extends StatefulWidget {
  const WebViewGatewayPage({
    super.key,
    this.currentLocale,
    this.onLocaleChanged,
  });

  final Locale? currentLocale;
  final ValueChanged<Locale?>? onLocaleChanged;

  @override
  State<WebViewGatewayPage> createState() => _WebViewGatewayPageState();
}

class _WebViewGatewayPageState extends State<WebViewGatewayPage> {
  final PasskeyBridge _passkeyBridge = PasskeyBridge();
  final TextEditingController _urlController = TextEditingController(
    text: 'https://passkey-gateway.local/',
  );

  InAppWebViewController? _webViewController;
  String? _polyfillScript;
  String? _testHtml;
  bool _forcePolyfill = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    final script = await PasskeyBridge.loadPolyfillScript(
      forcePolyfill: _forcePolyfill,
    );
    final html = await rootBundle.loadString('assets/html/test_passkey.html');
    if (!mounted) return;
    setState(() {
      _polyfillScript = script;
      _testHtml = html;
    });
  }

  Future<void> _toggleForcePolyfill(bool value) async {
    _forcePolyfill = value;
    final script = await PasskeyBridge.loadPolyfillScript(
      forcePolyfill: _forcePolyfill,
    );
    setState(() {
      _polyfillScript = script;
    });
    final controller = _webViewController;
    if (controller != null) {
      await controller.removeAllUserScripts();
      await controller.addUserScript(
        userScript: UserScript(
          source: script,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
        ),
      );
      await controller.reload();
    }
  }

  void _navigateToInput() {
    var input = _urlController.text.trim();
    if (input.isEmpty) return;
    if (input == 'https://passkey-gateway.local/' || input == 'local://test') {
      _loadTestPage();
      return;
    }
    if (!input.startsWith('http://') && !input.startsWith('https://')) {
      input = 'https://$input';
      _urlController.text = input;
    }
    _webViewController?.loadUrl(urlRequest: URLRequest(url: WebUri(input)));
  }

  void _loadTestPage() {
    final html = _testHtml;
    if (html == null) return;
    _urlController.text = 'https://passkey-gateway.local/';
    _webViewController?.loadData(
      data: html,
      baseUrl: WebUri('https://passkey-gateway.local/'),
    );
  }

  @override
  void dispose() {
    _passkeyBridge.dispose();
    _urlController.dispose();
    super.dispose();
  }

  String _localizedStatusLabel(
    PasskeySupportStatus status,
    AppLocalizations l10n,
  ) {
    if (status.nativeSupported == null) return l10n.statusDetecting;
    if (status.polyfillActive) {
      return status.forced
          ? l10n.statusPolyfillForced
          : l10n.statusPolyfillActive;
    }
    return l10n.statusNative;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final script = _polyfillScript;
    final html = _testHtml;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            IconButton(
              tooltip: l10n.navBack,
              icon: const Icon(Icons.arrow_back),
              onPressed: () => _webViewController?.goBack(),
            ),
            IconButton(
              tooltip: l10n.navReload,
              icon: const Icon(Icons.refresh),
              onPressed: () => _webViewController?.reload(),
            ),
            IconButton(
              tooltip: l10n.navTestPage,
              icon: const Icon(Icons.security),
              onPressed: _loadTestPage,
            ),
            Expanded(
              child: TextField(
                controller: _urlController,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.urlHint,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onSubmitted: (_) => _navigateToInput(),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<PasskeySupportStatus>(
              valueListenable: _passkeyBridge.status,
              builder: (context, status, _) {
                final color = status.polyfillActive
                    ? Colors.amber.shade700
                    : Colors.green.shade700;
                return Chip(
                  backgroundColor: color.withValues(alpha: 0.15),
                  label: Text(
                    _localizedStatusLabel(status, l10n),
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                );
              },
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'toggle_polyfill') {
                  _toggleForcePolyfill(!_forcePolyfill);
                } else if (value == 'lang_system') {
                  widget.onLocaleChanged?.call(null);
                } else if (value == 'lang_en') {
                  widget.onLocaleChanged?.call(const Locale('en'));
                } else if (value == 'lang_zh') {
                  widget.onLocaleChanged?.call(const Locale('zh'));
                }
              },
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  value: 'toggle_polyfill',
                  checked: _forcePolyfill,
                  child: Text(l10n.forcePolyfill),
                ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  enabled: false,
                  child: Text(
                    l10n.language,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                CheckedPopupMenuItem<String>(
                  value: 'lang_system',
                  checked: widget.currentLocale == null,
                  child: Text(l10n.languageSystem),
                ),
                CheckedPopupMenuItem<String>(
                  value: 'lang_en',
                  checked: widget.currentLocale?.languageCode == 'en',
                  child: Text(l10n.languageEn),
                ),
                CheckedPopupMenuItem<String>(
                  value: 'lang_zh',
                  checked: widget.currentLocale?.languageCode == 'zh',
                  child: Text(l10n.languageZh),
                ),
              ],
            ),
          ],
        ),
        bottom: _progress < 1.0
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(value: _progress),
              )
            : null,
      ),
      body: (script == null || html == null)
          ? const Center(child: CircularProgressIndicator())
          : InAppWebView(
              initialData: InAppWebViewInitialData(
                data: html,
                baseUrl: WebUri('https://passkey-gateway.local/'),
              ),
              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                useShouldOverrideUrlLoading: false,
              ),
              initialUserScripts: UnmodifiableListView<UserScript>([
                UserScript(
                  source: script,
                  injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  forMainFrameOnly: false,
                ),
              ]),
              onWebViewCreated: (controller) {
                _webViewController = controller;
                _passkeyBridge.attach(controller);
              },
              onProgressChanged: (controller, progress) {
                setState(() {
                  _progress = progress / 100.0;
                });
              },
              onLoadStop: (controller, url) {
                if (url != null) {
                  _urlController.text = url.toString();
                }
              },
            ),
    );
  }
}
