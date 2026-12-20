import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'passkey/passkey_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PasskeyGatewayApp());
}

class PasskeyGatewayApp extends StatelessWidget {
  const PasskeyGatewayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Passkey Gateway',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.lightBlue),
        useMaterial3: true,
      ),
      home: const WebViewGatewayPage(),
    );
  }
}

class WebViewGatewayPage extends StatefulWidget {
  const WebViewGatewayPage({super.key});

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

  @override
  Widget build(BuildContext context) {
    final script = _polyfillScript;
    final html = _testHtml;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => _webViewController?.goBack(),
            ),
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh),
              onPressed: () => _webViewController?.reload(),
            ),
            IconButton(
              tooltip: 'Built-in Test Page',
              icon: const Icon(Icons.security),
              onPressed: _loadTestPage,
            ),
            Expanded(
              child: TextField(
                controller: _urlController,
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Enter URL...',
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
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
                    status.label,
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                );
              },
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'toggle_polyfill') {
                  _toggleForcePolyfill(!_forcePolyfill);
                }
              },
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  value: 'toggle_polyfill',
                  checked: _forcePolyfill,
                  child: const Text('Force JS Polyfill'),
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
