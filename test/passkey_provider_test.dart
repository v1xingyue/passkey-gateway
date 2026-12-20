import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:passkey_gateway/passkey/passkey_provider.dart';

void main() {
  group('SoftwarePasskeyProvider', () {
    late SoftwarePasskeyProvider provider;

    setUp(() {
      provider = SoftwarePasskeyProvider();
    });

    test('reports UVPAA available', () async {
      expect(
        await provider.isUserVerifyingPlatformAuthenticatorAvailable(
          'https://example.com',
        ),
        isTrue,
      );
    });

    test('creates and retrieves credential for matching rpId', () async {
      final created = await provider.createCredential({
        'origin': 'https://example.com',
        'challenge': 'dGVzdC1jaGFsbGVuZ2U',
        'rp': {'id': 'example.com', 'name': 'Example'},
        'user': {'id': 'dXNlci0x', 'name': 'alice'},
      });

      expect(created['id'], isA<String>());
      expect(created['type'], 'public-key');

      final response = created['response'] as Map<String, dynamic>;
      final clientDataJson = utf8.decode(
        base64Url.decode(base64Url.normalize(response['clientDataJSON'] as String)),
      );
      expect(jsonDecode(clientDataJson)['type'], 'webauthn.create');

      final assertion = await provider.getCredential({
        'origin': 'https://example.com',
        'rpId': 'example.com',
        'challenge': 'YXV0aC1jaGFsbGVuZ2U',
        'allowCredentials': [
          {'type': 'public-key', 'id': created['id']},
        ],
      });

      expect(assertion['error'], isNull);
      expect(assertion['id'], created['id']);
      final authResp = assertion['response'] as Map<String, dynamic>;
      expect(authResp['signature'], isA<String>());
    });

    test('returns NotAllowedError when no credential matches', () async {
      final res = await provider.getCredential({
        'origin': 'https://unknown.example',
        'rpId': 'unknown.example',
        'challenge': 'dGVzdA',
        'allowCredentials': [],
      });

      expect(res['error'], isTrue);
      expect(res['name'], 'NotAllowedError');
    });
  });
}
