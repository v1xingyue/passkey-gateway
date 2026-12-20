# Passkey Gateway

Cross-platform Flutter WebView application targeting **Android, iOS, macOS, and Windows**, with automatic `PublicKeyCredential` detection, JavaScript polyfill injection, and English / Chinese localization.

- [Developer Guide (EN)](docs/DEVELOPMENT.md)
- [开发文档 (中文)](docs/DEVELOPMENT.zh-CN.md)

## How `PublicKeyCredential` Detection & Polyfill Works

1. At `DOCUMENT_START`, [`assets/js/passkey_polyfill.js`](assets/js/passkey_polyfill.js) is injected into every frame.
2. It checks whether `window.PublicKeyCredential` and `navigator.credentials.create` / `navigator.credentials.get` are natively available (or if **Force JS Polyfill** is enabled in the app menu).
3. When unsupported (or forced), it polyfills `window.PublicKeyCredential` (`isUserVerifyingPlatformAuthenticatorAvailable`, `isConditionalMediationAvailable`) and wraps `navigator.credentials.create` / `navigator.credentials.get`.
4. WebAuthn binary buffers (`ArrayBuffer` / `Uint8Array`) are serialized to `base64url`, sent to Dart via `window.flutter_inappwebview.callHandler(...)`, handled by [`PasskeyBridge`](lib/passkey/passkey_bridge.dart) and [`PasskeyProvider`](lib/passkey/passkey_provider.dart), and deserialized back into standard `PublicKeyCredential` response objects.
5. The app opens a built-in diagnostics & test page ([`assets/html/test_passkey.html`](assets/html/test_passkey.html)) in a secure context (`https://passkey-gateway.local/`) so you can verify detection, registration, and authentication immediately.

## Building with Docker

### Android & Tests (Linux Docker, works on macOS/Linux/Windows)

```bash
# Run flutter analyze + flutter test inside Docker
make test

# Build release APK inside Docker -> dist/android/passkey-gateway.apk
make android
```

### Windows (Windows Docker Host)

Building a Windows `.exe` requires MSVC / Visual Studio Build Tools:
- On a **Windows host with Windows Containers enabled**, use [`docker/Dockerfile.windows`](docker/Dockerfile.windows):
  ```bash
  make windows-docker
  ```
- On macOS/Linux hosts, Linux Docker cannot run MSVC natively; use the included GitHub Actions workflow [`.github/workflows/build.yml`](.github/workflows/build.yml) (`windows-latest`).

### iOS & macOS

Apple's toolchain (`xcodebuild` / CocoaPods) requires macOS and cannot run inside Linux Docker containers. Use:
- GitHub Actions (`macos-latest`) in [`.github/workflows/build.yml`](.github/workflows/build.yml), or
- A macOS host:
  ```bash
  flutter build macos --release
  flutter build ios --release --no-codesign
  ```
