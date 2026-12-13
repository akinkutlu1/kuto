/// Giriş yapmış bir kullanıcının uygulamayı kullanıp kullanamayacağına karar
/// verir. Flutter/Firebase bağımsızdır; birim testlerle doğrulanır.
library;

/// E-posta doğrulamasının zorunlu olduğu ilk gün. Bundan önce açılmış ve
/// bekleme listesinde kaydı olmayan eski hesaplar doğrulamasız devam eder.
final DateTime kEmailVerificationSince = DateTime.utc(2026, 12, 14);

enum AccessState { active, needsVerification }

/// [waitingStatus]: eski yönetici onayı düzenindeki `waiting_list` kaydının
/// durumu; kayıt yoksa `null`, okunamadıysa da `null` verilir.
AccessState accessFor({
  required bool isAdmin,
  required bool emailVerified,
  required String? waitingStatus,
  required DateTime? createdAt,
}) {
  if (isAdmin || emailVerified) return AccessState.active;
  // Yöneticinin daha önce onayladığı hesaplar.
  if (waitingStatus == 'approved') return AccessState.active;
  // Bekleme listesinden önceki dönemde açılmış hesaplar.
  if (waitingStatus == null &&
      createdAt != null &&
      createdAt.toUtc().isBefore(kEmailVerificationSince)) {
    return AccessState.active;
  }
  return AccessState.needsVerification;
}
