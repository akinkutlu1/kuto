/// Kuto'nun görünüm tanımları (ifade, aksesuar, süs). Flutter'a bağımlı
/// değildir; profil çıkartmaları gibi saf mantık dosyalarından kullanılabilir.
library;

enum KutoMood { idle, happy, sad, sleep }

/// [KutoMood]'un gözlerini geçersiz kılan ifadeler.
enum KutoEyes { normal, happy, closed, wink, surprised }

/// Kuto'nun üstüne giydirilebilen aksesuarlar.
enum KutoAccessory {
  gradCap,
  roundGlasses,
  sunglasses,
  crown,
  eyePatch,
  bandana,
  partyHat,
  headphones,
  beanie,
  scarf,
  wizardHat,
  chefHat,
  flower,
  headband,
  nightcap,
  tear,
  medal,
}

/// Çıkartma zeminindeki süsler.
enum KutoDecor { none, hearts, sparkles, confetti, night, notes, snow }

/// Durağan bir Kuto görünümü (ör. profil çıkartması).
class KutoLook {
  final KutoMood mood;
  final KutoEyes? eyes;
  final Set<KutoAccessory> accessories;
  final KutoDecor decor;
  final double tilt;
  final bool beakOpen;

  const KutoLook({
    this.mood = KutoMood.idle,
    this.eyes,
    this.accessories = const {},
    this.decor = KutoDecor.none,
    this.tilt = 0,
    this.beakOpen = false,
  });
}
