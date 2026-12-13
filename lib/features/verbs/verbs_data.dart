class VerbData {
  final String turkish;
  final String baseForm;
  final String pastSimple;
  final String pastParticiple;

  const VerbData({
    required this.turkish,
    required this.baseForm,
    required this.pastSimple,
    required this.pastParticiple,
  });
}

class VerbsDataset {
  static const List<VerbData> verbs = [
    // First set of verbs (lines 1-43, 45-87, 89-131, 133-175)
    VerbData(turkish: 'kesmek', baseForm: 'cut', pastSimple: 'cut', pastParticiple: 'cut'),
    VerbData(turkish: 'incitmek', baseForm: 'hurt', pastSimple: 'hurt', pastParticiple: 'hurt'),
    VerbData(turkish: 'okumak', baseForm: 'read', pastSimple: 'read', pastParticiple: 'read'),
    VerbData(turkish: 'koymak', baseForm: 'put', pastSimple: 'put', pastParticiple: 'put'),
    VerbData(turkish: 'vurmak', baseForm: 'hit', pastSimple: 'hit', pastParticiple: 'hit'),
    VerbData(turkish: 'mal olmak', baseForm: 'cost', pastSimple: 'cost', pastParticiple: 'cost'),
    VerbData(turkish: 'kapatmak', baseForm: 'shut', pastSimple: 'shut', pastParticiple: 'shut'),
    VerbData(turkish: 'kastetmek', baseForm: 'mean', pastSimple: 'meant', pastParticiple: 'meant'),
    VerbData(turkish: 'öğretmek', baseForm: 'teach', pastSimple: 'taught', pastParticiple: 'taught'),
    VerbData(turkish: 'satın almak', baseForm: 'buy', pastSimple: 'bought', pastParticiple: 'bought'),
    VerbData(turkish: 'yakalamak', baseForm: 'catch', pastSimple: 'caught', pastParticiple: 'caught'),
    VerbData(turkish: 'dövüşmek', baseForm: 'fight', pastSimple: 'fought', pastParticiple: 'fought'),
    VerbData(turkish: 'bulmak', baseForm: 'find', pastSimple: 'found', pastParticiple: 'found'),
    VerbData(turkish: 'düşünmek', baseForm: 'think', pastSimple: 'thought', pastParticiple: 'thought'),
    VerbData(turkish: 'getirmek', baseForm: 'bring', pastSimple: 'brought', pastParticiple: 'brought'),
    VerbData(turkish: 'ayakta durmak', baseForm: 'stand', pastSimple: 'stood', pastParticiple: 'stood'),
    VerbData(turkish: 'anlamak', baseForm: 'understand', pastSimple: 'understood', pastParticiple: 'understood'),
    VerbData(turkish: 'tutmak', baseForm: 'hold', pastSimple: 'held', pastParticiple: 'held'),
    VerbData(turkish: 'duymak', baseForm: 'hear', pastSimple: 'heard', pastParticiple: 'heard'),
    VerbData(turkish: 'asmak', baseForm: 'hang', pastSimple: 'hung', pastParticiple: 'hung'),
    VerbData(turkish: 'satmak', baseForm: 'sell', pastSimple: 'sold', pastParticiple: 'sold'),
    VerbData(turkish: 'sahip olmak', baseForm: 'have', pastSimple: 'had', pastParticiple: 'had'),
    VerbData(turkish: 'demek/söylemek', baseForm: 'say', pastSimple: 'said', pastParticiple: 'said'),
    VerbData(turkish: 'söylemek/anlatmak', baseForm: 'tell', pastSimple: 'told', pastParticiple: 'told'),
    VerbData(turkish: 'ödemek', baseForm: 'pay', pastSimple: 'paid', pastParticiple: 'paid'),
    VerbData(turkish: 'kazanmak', baseForm: 'win', pastSimple: 'won', pastParticiple: 'won'),
    VerbData(turkish: 'yapmak (üretmek)', baseForm: 'make', pastSimple: 'made', pastParticiple: 'made'),
    VerbData(turkish: 'uyumak', baseForm: 'sleep', pastSimple: 'slept', pastParticiple: 'slept'),
    VerbData(turkish: 'buluşmak', baseForm: 'meet', pastSimple: 'met', pastParticiple: 'met'),
    VerbData(turkish: 'kaybetmek', baseForm: 'lose', pastSimple: 'lost', pastParticiple: 'lost'),
    VerbData(turkish: 'ayrılmak', baseForm: 'leave', pastSimple: 'left', pastParticiple: 'left'),
    VerbData(turkish: 'öğrenmek', baseForm: 'learn', pastSimple: 'learnt', pastParticiple: 'learnt'),
    VerbData(turkish: 'oturmak', baseForm: 'sit', pastSimple: 'sat', pastParticiple: 'sat'),
    VerbData(turkish: 'hissetmek', baseForm: 'feel', pastSimple: 'felt', pastParticiple: 'felt'),
    VerbData(turkish: 'yanmak', baseForm: 'burn', pastSimple: 'burnt', pastParticiple: 'burnt'),
    VerbData(turkish: 'göndermek', baseForm: 'send', pastSimple: 'sent', pastParticiple: 'sent'),
    VerbData(turkish: 'korumak, tutmak', baseForm: 'keep', pastSimple: 'kept', pastParticiple: 'kept'),
    VerbData(turkish: 'inşa etmek', baseForm: 'build', pastSimple: 'built', pastParticiple: 'built'),
    VerbData(turkish: 'harcamak', baseForm: 'spend', pastSimple: 'spent', pastParticiple: 'spent'),
    VerbData(turkish: 'yakmak/aydınlatmak', baseForm: 'light', pastSimple: 'lit', pastParticiple: 'lit'),
    VerbData(turkish: 'almak/elde etmek', baseForm: 'get', pastSimple: 'got', pastParticiple: 'got'),
    VerbData(turkish: 'beslemek', baseForm: 'feed', pastSimple: 'fed', pastParticiple: 'fed'),
    VerbData(turkish: 'kazmak', baseForm: 'dig', pastSimple: 'dug', pastParticiple: 'dug'),

    // Second set of verbs (lines 177-219, 221-263, 265-307, 309-351)
    VerbData(turkish: 'ısırmak', baseForm: 'bite', pastSimple: 'bit', pastParticiple: 'bitten'),
    VerbData(turkish: 'kırmak', baseForm: 'break', pastSimple: 'broke', pastParticiple: 'broken'),
    VerbData(turkish: 'seçmek', baseForm: 'choose', pastSimple: 'chose', pastParticiple: 'chosen'),
    VerbData(turkish: 'sürmek (araba vs.)', baseForm: 'drive', pastSimple: 'drove', pastParticiple: 'driven'),
    VerbData(turkish: 'yemek', baseForm: 'eat', pastSimple: 'ate', pastParticiple: 'eaten'),
    VerbData(turkish: 'düşmek', baseForm: 'fall', pastSimple: 'fell', pastParticiple: 'fallen'),
    VerbData(turkish: 'unutmak', baseForm: 'forget', pastSimple: 'forgot', pastParticiple: 'forgotten'),
    VerbData(turkish: 'bağışlamak', baseForm: 'forgive', pastSimple: 'forgave', pastParticiple: 'forgiven'),
    VerbData(turkish: 'donmak', baseForm: 'freeze', pastSimple: 'froze', pastParticiple: 'frozen'),
    VerbData(turkish: 'vermek', baseForm: 'give', pastSimple: 'gave', pastParticiple: 'given'),
    VerbData(turkish: 'saklamak/saklanmak', baseForm: 'hide', pastSimple: 'hid', pastParticiple: 'hidden'),
    VerbData(turkish: 'konuşmak', baseForm: 'speak', pastSimple: 'spoke', pastParticiple: 'spoken'),
    VerbData(turkish: 'çalmak (para vs.)', baseForm: 'steal', pastSimple: 'stole', pastParticiple: 'stolen'),
    VerbData(turkish: 'giymek', baseForm: 'wear', pastSimple: 'wore', pastParticiple: 'worn'),
    VerbData(turkish: 'görmek', baseForm: 'see', pastSimple: 'saw', pastParticiple: 'seen'),
    VerbData(turkish: 'almak/götürmek', baseForm: 'take', pastSimple: 'took', pastParticiple: 'taken'),
    VerbData(turkish: 'yazmak', baseForm: 'write', pastSimple: 'wrote', pastParticiple: 'written'),
    VerbData(turkish: 'uçmak', baseForm: 'fly', pastSimple: 'flew', pastParticiple: 'flown'),
    VerbData(turkish: 'üflemek/esmek', baseForm: 'blow', pastSimple: 'blew', pastParticiple: 'blown'),
    VerbData(turkish: 'başlamak', baseForm: 'begin', pastSimple: 'began', pastParticiple: 'begun'),
    VerbData(turkish: 'gelmek', baseForm: 'come', pastSimple: 'came', pastParticiple: 'come'),
    VerbData(turkish: 'yapmak (etmek)', baseForm: 'do', pastSimple: 'did', pastParticiple: 'done'),
    VerbData(turkish: 'içmek', baseForm: 'drink', pastSimple: 'drank', pastParticiple: 'drunk'),
    VerbData(turkish: 'söylemek (şarkı)', baseForm: 'sing', pastSimple: 'sang', pastParticiple: 'sung'),
    VerbData(turkish: 'gitmek', baseForm: 'go', pastSimple: 'went', pastParticiple: 'gone'),
    VerbData(turkish: 'bilmek', baseForm: 'know', pastSimple: 'knew', pastParticiple: 'known'),
    VerbData(turkish: 'koşmak', baseForm: 'run', pastSimple: 'ran', pastParticiple: 'run'),
    VerbData(turkish: 'yüzmek', baseForm: 'swim', pastSimple: 'swam', pastParticiple: 'swum'),
    VerbData(turkish: 'batmak', baseForm: 'sink', pastSimple: 'sank', pastParticiple: 'sunk'),
    VerbData(turkish: 'çalmak (zil vb.)', baseForm: 'ring', pastSimple: 'rang', pastParticiple: 'rung'),
    VerbData(turkish: 'uzanmak/yatmak', baseForm: 'lie', pastSimple: 'lay', pastParticiple: 'lain'),
    VerbData(turkish: 'yemin etmek/küfretmek', baseForm: 'swear', pastSimple: 'swore', pastParticiple: 'sworn'),
    VerbData(turkish: 'yırtmak', baseForm: 'tear', pastSimple: 'tore', pastParticiple: 'torn'),
    VerbData(turkish: 'uyanmak/uyandırmak', baseForm: 'wake', pastSimple: 'woke', pastParticiple: 'woken'),
    VerbData(turkish: 'çizmek', baseForm: 'draw', pastSimple: 'drew', pastParticiple: 'drawn'),
    VerbData(turkish: 'büyütmek, büyümek', baseForm: 'grow', pastSimple: 'grew', pastParticiple: 'grown'),
    VerbData(turkish: 'atmak', baseForm: 'throw', pastSimple: 'threw', pastParticiple: 'thrown'),
    VerbData(turkish: 'binmek', baseForm: 'ride', pastSimple: 'rode', pastParticiple: 'ridden'),
    VerbData(turkish: 'yükselmek', baseForm: 'rise', pastSimple: 'rose', pastParticiple: 'risen'),
    VerbData(turkish: 'dövmek', baseForm: 'beat', pastSimple: 'beat', pastParticiple: 'beaten'),
    VerbData(turkish: 'yasaklamak', baseForm: 'forbid', pastSimple: 'forbade', pastParticiple: 'forbidden'),
    VerbData(turkish: 'sallamak/çalkalamak', baseForm: 'shake', pastSimple: 'shook', pastParticiple: 'shaken'),
    VerbData(turkish: 'küçülmek/küçültmek', baseForm: 'shrink', pastSimple: 'shrank', pastParticiple: 'shrunk'),
  ];

  // Helper methods to get verbs by different criteria
  static List<VerbData> getVerbsByTurkish(String turkish) {
    return verbs.where((verb) => verb.turkish.toLowerCase().contains(turkish.toLowerCase())).toList();
  }

  static List<VerbData> getVerbsByEnglish(String english) {
    return verbs.where((verb) => 
      verb.baseForm.toLowerCase().contains(english.toLowerCase()) ||
      verb.pastSimple.toLowerCase().contains(english.toLowerCase()) ||
      verb.pastParticiple.toLowerCase().contains(english.toLowerCase())
    ).toList();
  }

  static VerbData? getVerbByBaseForm(String baseForm) {
    try {
      return verbs.firstWhere((verb) => verb.baseForm.toLowerCase() == baseForm.toLowerCase());
    } catch (e) {
      return null;
    }
  }

  static List<VerbData> getIrregularVerbs() {
    return verbs.where((verb) => 
      verb.baseForm != verb.pastSimple || 
      verb.baseForm != verb.pastParticiple ||
      verb.pastSimple != verb.pastParticiple
    ).toList();
  }

  static List<VerbData> getRegularVerbs() {
    return verbs.where((verb) => 
      verb.baseForm == verb.pastSimple && 
      verb.baseForm == verb.pastParticiple &&
      verb.pastSimple == verb.pastParticiple
    ).toList();
  }

  // Get total count
  static int get totalCount => verbs.length;

  // Get first set count (43 verbs)
  static int get firstSetCount => 43;

  // Get second set count (43 verbs)
  static int get secondSetCount => 43;
}
