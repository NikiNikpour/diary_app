import 'package:diary_app/features/security/data/pin_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/test_credentials.dart';

void main() {
  test('stores a salted verifier, verifies a PIN, and rate limits repeated failures', () async {
    final store = TestCredentials();
    final service = PinService(store);
    expect(await service.enabled(), isFalse);
    await service.set('1234');
    final first = store.value;
    expect(first, isNot('1234'));
    await service.set('1234');
    expect(store.value, isNot(first));
    expect(await service.verify('1234'), isTrue);
    for (var attempt = 0; attempt < 3; attempt++) {
      expect(await service.verify('9876'), isFalse);
    }
    expect(service.remaining, greaterThan(Duration.zero));
    expect(await service.verify('1234'), isFalse);
    await service.disable();
    expect(await service.enabled(), isFalse);
  });
}
