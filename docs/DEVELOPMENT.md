# Developer Guide

This document describes the architecture, local development workflow, localization (i18n), provider extensibility, and multi-platform CI/CD release pipeline for **Passkey Gateway**.

## 1. Architecture Overview

Passkey Gateway embeds a cross-platform `InAppWebView` (`flutter_inappwebview`) and injects a WebAuthn/Passkey polyfill at `DOCUMENT_START`:

```text
Web Page (navigator.credentials.create / get)
   │
   ▼  (if native PublicKeyCredential is missing, or Force JS Polyfill is enabled)
assets/js/passkey_polyfill.js
   │  - Serializes ArrayBuffer / Uint8Array to base64url
   │  - Sends status via callHandler('passkeySupportReport', ...)
   │  - Invokes callHandler('passkeyIsUVPAA' | 'passkeyCreate' | 'passkeyGet', ...)
   ▼
lib/passkey/passkey_bridge.dart (PasskeyBridge)
   │  - Registers JS handlers on InAppWebViewController
   │  - Tracks PasskeySupportStatus via ValueNotifier
   ▼
lib/passkey/passkey_provider.dart (PasskeyProvider)
   └─ SoftwarePasskeyProvider (default in-memory ECDSA P-256 + CBOR/COSE implementation)
```

### Key Files

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | App entry point, `PasskeyGatewayApp`, `WebViewGatewayPage` toolbar, URL navigation, language switcher, and `Force JS Polyfill` toggle. |
| `lib/passkey/passkey_bridge.dart` | `PasskeySupportStatus` and `PasskeyBridge` connecting WebView JS handlers to `PasskeyProvider`. |
| `lib/passkey/passkey_provider.dart` | `PasskeyProvider` interface and `SoftwarePasskeyProvider` implementation. |
| `assets/js/passkey_polyfill.js` | `DOCUMENT_START` script for WebAuthn detection and polyfill injection. |
| `assets/html/test_passkey.html` | Built-in diagnostics page served at `https://passkey-gateway.local/`. |
| `lib/l10n/` | English (`app_en.arb`) and Chinese (`app_zh.arb`) localization bundles + generated `app_localizations*.dart`. |
| `test/` | Unit tests for `PasskeyProvider` and `PasskeySupportStatus`. |
| `.github/workflows/build.yml` | Multi-platform CI build & GitHub Release workflow. |

## 2. Local Development Setup

### Prerequisites

- **Flutter SDK**: `>= 3.22.0` (Dart `>= 3.4.0`)
- **Android / Tests (via Docker)**: Docker & Docker Compose
- **macOS / iOS**: macOS with Xcode & CocoaPods
- **Windows**: Windows 10/11 with Visual Studio 2022 (Desktop development with C++ workload)

### Common Commands

```bash
# Install dependencies and generate localization files
flutter pub get
flutter gen-l10n

# Static analysis & unit tests
flutter analyze
flutter test

# Run via Docker (consistent with CI)
make test
make android
```

## 3. Localization (English & Chinese)

Localization uses Flutter's official `flutter_localizations` and `gen-l10n` toolchain configured in `l10n.yaml` and `pubspec.yaml` (`generate: true`).

- Template ARB: `lib/l10n/app_en.arb`
- Chinese ARB: `lib/l10n/app_zh.arb`
- Generated files: `lib/l10n/app_localizations.dart` (loaded automatically by `flutter pub get` / `flutter build` / `flutter gen-l10n`).

### Adding a New String

1. Add the key and English value to `lib/l10n/app_en.arb`.
2. Add the same key and Chinese translation to `lib/l10n/app_zh.arb`.
3. Run `flutter gen-l10n` to regenerate `app_localizations*.dart`.
4. Access the string in widgets via `AppLocalizations.of(context)!.<key>`.

Users can also switch between **System Default**, **English**, and **中文** at runtime from the top-right overflow menu.

## 4. Extending `PasskeyProvider`

`SoftwarePasskeyProvider` in `lib/passkey/passkey_provider.dart` provides an in-memory software authenticator (P-256 ECDSA, CBOR attestationObject, COSE public key, and authenticatorData) for testing and environments without platform WebAuthn.

To integrate a platform authenticator (e.g., Android Credential Manager, Apple `ASAuthorizationController`, or Windows Hello):

1. Implement the `PasskeyProvider` interface:
   - `isUserVerifyingPlatformAuthenticatorAvailable(String origin)`
   - `createCredential(Map<String, dynamic> request)`
   - `getCredential(Map<String, dynamic> request)`
2. Pass your implementation into `PasskeyBridge(provider: MyPlatformPasskeyProvider())` in `lib/main.dart`.

## 5. Multi-Platform Builds & Releases

The GitHub Actions workflow `.github/workflows/build.yml` builds production artifacts on every push/PR and publishes a GitHub Release when pushing a `v*` tag:

| Platform | Runner | Release Artifact |
| --- | --- | --- |
| Android | `ubuntu-latest` (Docker) | `passkey-gateway-android.apk` |
| iOS | `macos-latest` | `passkey-gateway-ios.ipa` (`Payload/Runner.app`) |
| macOS (x86_64 + arm64) | `macos-latest` | `passkey-gateway-macos-universal.app.zip` |
| Windows (x64) | `windows-latest` | `passkey-gateway-windows-x64.zip` |
| Windows (arm64) | `windows-11-arm` | `passkey-gateway-windows-arm64.zip` |

To create a new release:

```bash
git tag v0.1.2
git push origin v0.1.2
```
