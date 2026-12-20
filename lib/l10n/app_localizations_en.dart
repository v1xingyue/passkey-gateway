// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Passkey Gateway';

  @override
  String get navBack => 'Back';

  @override
  String get navReload => 'Reload';

  @override
  String get navTestPage => 'Built-in Test Page';

  @override
  String get urlHint => 'Enter URL...';

  @override
  String get forcePolyfill => 'Force JS Polyfill';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System Default';

  @override
  String get languageEn => 'English';

  @override
  String get languageZh => '中文';

  @override
  String get statusDetecting => 'Detecting...';

  @override
  String get statusNative => 'Native WebAuthn';

  @override
  String get statusPolyfillActive => 'Polyfill Active';

  @override
  String get statusPolyfillForced => 'Polyfill (Forced)';
}
