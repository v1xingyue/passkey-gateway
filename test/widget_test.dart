import 'package:flutter_test/flutter_test.dart';
import 'package:passkey_gateway/passkey/passkey_bridge.dart';

void main() {
  test('PasskeySupportStatus reports expected labels', () {
    expect(const PasskeySupportStatus().label, 'Detecting...');
    expect(
      const PasskeySupportStatus(nativeSupported: true, polyfillActive: false)
          .label,
      'Native WebAuthn',
    );
    expect(
      const PasskeySupportStatus(nativeSupported: false, polyfillActive: true)
          .label,
      'Polyfill Active',
    );
    expect(
      const PasskeySupportStatus(
        nativeSupported: true,
        polyfillActive: true,
        forced: true,
      ).label,
      'Polyfill (Forced)',
    );
  });
}
