/// Web dışı platformlar: tarayıcı konuşma motoru yok, [EnglishTts] eklentiyi
/// kullanır.
library;

bool get webSpeechAvailable => false;

void webSpeak(String text, {required double rate}) {}

void webStop() {}
