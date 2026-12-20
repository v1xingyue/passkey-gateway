// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Passkey 网关';

  @override
  String get navBack => '后退';

  @override
  String get navReload => '刷新';

  @override
  String get navTestPage => '内置测试页';

  @override
  String get urlHint => '输入网址...';

  @override
  String get forcePolyfill => '强制启用 JS Polyfill';

  @override
  String get language => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageEn => 'English';

  @override
  String get languageZh => '中文';

  @override
  String get statusDetecting => '检测中...';

  @override
  String get statusNative => '原生 WebAuthn';

  @override
  String get statusPolyfillActive => 'Polyfill 已激活';

  @override
  String get statusPolyfillForced => 'Polyfill（强制）';
}
