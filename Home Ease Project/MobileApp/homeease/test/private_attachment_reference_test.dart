import 'package:flutter_test/flutter_test.dart';
import 'package:homeease/services/hardware_interoperability.dart';

void main() {
  const storageUrl = 'https://project.example/storage/v1';

  test('parses a stored private reference without a network client', () {
    expect(
      HardwareInteroperability.privatePhotoReference(
        'verification-docs/worker-1/front.jpg',
      ),
      (bucket: 'verification-docs', path: 'worker-1/front.jpg'),
    );
  });

  test('maps a legacy same-origin public URL to its exact object path', () {
    expect(
      HardwareInteroperability.privatePhotoReference(
        '$storageUrl/object/public/disputes/worker-1/photo%20one.jpg',
        storageUrl: storageUrl,
      ),
      (bucket: 'disputes', path: 'worker-1/photo one.jpg'),
    );
  });

  test('rejects foreign URLs and leaves non-private buckets alone', () {
    for (final reference in [
      'https://other.example/storage/v1/object/public/receipts/receipt.jpg',
      '$storageUrl/object/public/profile-photos/avatar.jpg',
      'profile-photos/avatar.jpg',
    ]) {
      expect(
        HardwareInteroperability.privatePhotoReference(
          reference,
          storageUrl: storageUrl,
        ),
        isNull,
        reason: reference,
      );
    }
  });
}
