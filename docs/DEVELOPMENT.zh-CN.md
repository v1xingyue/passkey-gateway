# 开发文档

本文档介绍 **Passkey Gateway** 的整体架构、本地开发环境搭建、中英文国际化（i18n）、`PasskeyProvider` 扩展方式以及多平台 CI/CD 发布流程。

## 1. 架构概览

Passkey Gateway 基于跨平台 `InAppWebView`（`flutter_inappwebview`），在页面 `DOCUMENT_START` 阶段注入 WebAuthn/Passkey 检测与 Polyfill 脚本：

```text
网页侧 (navigator.credentials.create / get)
   │
   ▼  （当原生 PublicKeyCredential 不可用，或手动开启“强制启用 JS Polyfill”时）
assets/js/passkey_polyfill.js
   │  - 将 ArrayBuffer / Uint8Array 序列化为 base64url
   │  - 通过 callHandler('passkeySupportReport', ...) 上报支持状态
   │  - 通过 callHandler('passkeyIsUVPAA' | 'passkeyCreate' | 'passkeyGet', ...) 转发请求
   ▼
lib/passkey/passkey_bridge.dart (PasskeyBridge)
   │  - 向 InAppWebViewController 注册 JS Handler
   │  - 通过 ValueNotifier 维护 PasskeySupportStatus 状态
   ▼
lib/passkey/passkey_provider.dart (PasskeyProvider)
   └─ SoftwarePasskeyProvider（内置纯软件 ECDSA P-256 + CBOR/COSE 实现）
```

### 核心目录与文件

| 路径 | 说明 |
| --- | --- |
| `lib/main.dart` | 应用入口、`PasskeyGatewayApp`、`WebViewGatewayPage` 导航栏、语言切换与 Polyfill 开关。 |
| `lib/passkey/passkey_bridge.dart` | `PasskeySupportStatus` 与 `PasskeyBridge`，负责 WebView JS 与 Dart Provider 桥接。 |
| `lib/passkey/passkey_provider.dart` | `PasskeyProvider` 抽象接口及默认 `SoftwarePasskeyProvider` 实现。 |
| `assets/js/passkey_polyfill.js` | `DOCUMENT_START` 注入脚本，负责能力探测与 WebAuthn Polyfill。 |
| `assets/html/test_passkey.html` | 内置诊断测试页，运行在 `https://passkey-gateway.local/`。 |
| `lib/l10n/` | 英文（`app_en.arb`）与中文（`app_zh.arb`）语言包及生成的 `app_localizations*.dart`。 |
| `test/` | `PasskeyProvider` 与 `PasskeySupportStatus` 单元测试。 |
| `.github/workflows/build.yml` | 多平台构建与 GitHub Release 自动发布工作流。 |

## 2. 本地开发环境

### 环境要求

- **Flutter SDK**：`>= 3.22.0`（Dart `>= 3.4.0`）
- **Android / 测试（Docker 方式）**：Docker 与 Docker Compose
- **macOS / iOS**：macOS + Xcode + CocoaPods
- **Windows**：Windows 10/11 + Visual Studio 2022（包含“使用 C++ 的桌面开发”工作负载）

### 常用命令

```bash
# 拉取依赖并生成多语言代码
flutter pub get
flutter gen-l10n

# 静态检查与单元测试
flutter analyze
flutter test

# 使用 Docker 运行测试与构建（与 CI 一致）
make test
make android
```

## 3. 中英文语言包（i18n）

项目使用 Flutter 官方 `flutter_localizations` 与 `gen-l10n` 方案，配置位于 `l10n.yaml` 与 `pubspec.yaml`（`generate: true`）：

- 英文模板：`lib/l10n/app_en.arb`
- 中文翻译：`lib/l10n/app_zh.arb`
- 生成代码：`lib/l10n/app_localizations.dart`

### 新增文案流程

1. 在 `lib/l10n/app_en.arb` 中添加字段与英文文案。
2. 在 `lib/l10n/app_zh.arb` 中添加同名字段与中文翻译。
3. 运行 `flutter gen-l10n` 重新生成 `app_localizations*.dart`。
4. 在 UI 中通过 `AppLocalizations.of(context)!.<key>` 读取。

应用内右上角菜单支持在 **跟随系统**、**English**、**中文** 之间实时切换。

## 4. 扩展 `PasskeyProvider`

`lib/passkey/passkey_provider.dart` 中的 `SoftwarePasskeyProvider` 实现了内存态软件认证器（P-256 ECDSA、CBOR `attestationObject`、COSE 公钥与 `authenticatorData`），用于在不支持原生 WebAuthn 的 WebView 环境中进行调试或软件兜底。

如需接入系统原生认证器（如 Android Credential Manager、Apple `ASAuthorizationController` 或 Windows Hello）：

1. 实现 `PasskeyProvider` 接口：
   - `isUserVerifyingPlatformAuthenticatorAvailable(String origin)`
   - `createCredential(Map<String, dynamic> request)`
   - `getCredential(Map<String, dynamic> request)`
2. 在 `lib/main.dart` 中将自定义实例传入 `PasskeyBridge(provider: MyPlatformPasskeyProvider())`。

## 5. 多平台构建与发布

`.github/workflows/build.yml` 会在每次 push / PR 时构建全平台产物，并在推送 `v*` 标签时自动创建 GitHub Release：

| 平台 | Runner | Release 产物 |
| --- | --- | --- |
| Android | `ubuntu-latest` (Docker) | `passkey-gateway-android.apk` |
| iOS | `macos-latest` | `passkey-gateway-ios.ipa`（`Payload/Runner.app`） |
| macOS（x86_64 + arm64） | `macos-latest` | `passkey-gateway-macos-universal.app.zip` |
| Windows（x64） | `windows-latest` | `passkey-gateway-windows-x64.zip` |
| Windows（arm64） | `windows-11-arm` | `passkey-gateway-windows-arm64.zip` |

发布新版本：

```bash
git tag v0.1.2
git push origin v0.1.2
```
