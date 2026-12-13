import 'package:flutter_test/flutter_test.dart';
import 'package:learn_words/features/auth/access_logic.dart';

void main() {
  final old = DateTime.utc(2025, 3, 1);
  final fresh = DateTime.utc(2027, 1, 5);

  AccessState of({
    bool admin = false,
    bool verified = false,
    String? status,
    DateTime? created,
  }) => accessFor(
    isAdmin: admin,
    emailVerified: verified,
    waitingStatus: status,
    createdAt: created,
  );

  test('doğrulanmış e-posta ve yönetici her zaman girer', () {
    expect(of(verified: true, created: fresh), AccessState.active);
    expect(of(admin: true, created: fresh), AccessState.active);
    expect(of(verified: true, status: 'pending'), AccessState.active);
  });

  test('yeni ve doğrulanmamış hesap doğrulama ister', () {
    expect(of(created: fresh), AccessState.needsVerification);
    expect(of(created: null), AccessState.needsVerification);
  });

  test('eski düzenin hesapları korunur', () {
    expect(of(status: 'approved', created: fresh), AccessState.active);
    expect(of(created: old), AccessState.active);
    // Onay bekleyen eski hesap artık e-postasını doğrulayarak girer.
    expect(of(status: 'pending', created: old), AccessState.needsVerification);
  });
}
