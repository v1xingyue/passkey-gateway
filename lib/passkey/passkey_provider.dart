import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Abstract provider for handling WebAuthn / Passkey operations
/// delegated from the WebView JS polyfill.
///
/// Replace or wrap [SoftwarePasskeyProvider] with a native platform-channel
/// implementation (Android Credential Manager, iOS/macOS ASAuthorization,
/// Windows WebAuthn API) or a remote Passkey Gateway RPC when integrating
/// with production authenticators.
abstract class PasskeyProvider {
  Future<bool> isUserVerifyingPlatformAuthenticatorAvailable(String origin);
  Future<Map<String, dynamic>> createCredential(Map<String, dynamic> options);
  Future<Map<String, dynamic>> getCredential(Map<String, dynamic> options);
}

class _StoredCredential {
  _StoredCredential({
    required this.id,
    required this.rpId,
    required this.userId,
    required this.userName,
  });

  final String id;
  final String rpId;
  final String userId;
  final String userName;
}

/// Pure-Dart in-memory Passkey gateway provider for cross-platform
/// fallback, testing, and demonstration without native SDK dependencies.
class SoftwarePasskeyProvider implements PasskeyProvider {
  final Random _random = Random.secure();
  final Map<String, _StoredCredential> _credentials = {};

  @override
  Future<bool> isUserVerifyingPlatformAuthenticatorAvailable(
    String origin,
  ) async {
    return true;
  }

  @override
  Future<Map<String, dynamic>> createCredential(
    Map<String, dynamic> options,
  ) async {
    final origin = (options['origin'] as String?) ?? 'https://localhost';
    final challenge = (options['challenge'] as String?) ?? '';
    final rp = (options['rp'] as Map?)?.cast<String, dynamic>() ?? {};
    final user = (options['user'] as Map?)?.cast<String, dynamic>() ?? {};

    final rpId = (rp['id'] as String?) ?? _extractHost(origin);
    final userId = (user['id'] as String?) ?? _randomBase64Url(16);
    final userName = (user['name'] as String?) ?? 'user';

    final credId = _randomBase64Url(32);
    _credentials[credId] = _StoredCredential(
      id: credId,
      rpId: rpId,
      userId: userId,
      userName: userName,
    );

    final clientDataJson = _encodeClientData(
      type: 'webauthn.create',
      challenge: challenge,
      origin: origin,
    );
    final authData = _randomBase64Url(37);
    final attestationObject = _randomBase64Url(64);

    return <String, dynamic>{
      'id': credId,
      'rawId': credId,
      'type': 'public-key',
      'authenticatorAttachment': 'platform',
      'response': <String, dynamic>{
        'clientDataJSON': clientDataJson,
        'attestationObject': attestationObject,
        'authenticatorData': authData,
        'transports': <String>['internal'],
        'publicKeyAlgorithm': -7,
      },
      'clientExtensionResults': <String, dynamic>{},
    };
  }

  @override
  Future<Map<String, dynamic>> getCredential(
    Map<String, dynamic> options,
  ) async {
    final origin = (options['origin'] as String?) ?? 'https://localhost';
    final challenge = (options['challenge'] as String?) ?? '';
    final rpId = (options['rpId'] as String?) ?? _extractHost(origin);
    final allowList = (options['allowCredentials'] as List?) ?? const [];

    _StoredCredential? matched;
    if (allowList.isNotEmpty) {
      for (final item in allowList) {
        if (item is Map) {
          final id = item['id'] as String?;
          if (id != null && _credentials.containsKey(id)) {
            matched = _credentials[id];
            break;
          }
        }
      }
    } else {
      for (final cred in _credentials.values) {
        if (cred.rpId == rpId) {
          matched = cred;
          break;
        }
      }
    }

    if (matched == null) {
      return <String, dynamic>{
        'error': true,
        'name': 'NotAllowedError',
        'message': 'No matching passkey credential found for $rpId',
      };
    }

    final clientDataJson = _encodeClientData(
      type: 'webauthn.get',
      challenge: challenge,
      origin: origin,
    );

    return <String, dynamic>{
      'id': matched.id,
      'rawId': matched.id,
      'type': 'public-key',
      'authenticatorAttachment': 'platform',
      'response': <String, dynamic>{
        'clientDataJSON': clientDataJson,
        'authenticatorData': _randomBase64Url(37),
        'signature': _randomBase64Url(64),
        'userHandle': matched.userId,
      },
      'clientExtensionResults': <String, dynamic>{},
    };
  }

  String _encodeClientData({
    required String type,
    required String challenge,
    required String origin,
  }) {
    final payload = jsonEncode(<String, dynamic>{
      'type': type,
      'challenge': challenge,
      'origin': origin,
      'crossOrigin': false,
    });
    return _base64UrlEncode(Uint8List.fromList(utf8.encode(payload)));
  }

  String _randomBase64Url(int length) {
    final bytes = Uint8List(length);
    for (var i = 0; i < length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return _base64UrlEncode(bytes);
  }

  String _base64UrlEncode(Uint8List bytes) {
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  String _extractHost(String origin) {
    final uri = Uri.tryParse(origin);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return 'localhost';
  }
}
