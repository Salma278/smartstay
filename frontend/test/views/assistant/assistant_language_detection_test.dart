import 'package:flutter_test/flutter_test.dart';
import 'package:smartstay/views/assistant/assistant_language_detector.dart';

void main() {
  test('n7eb logement 9rib lel fac -> tunisian', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      'n7eb logement 9rib lel fac',
    );
    expect(lang, AssistantLanguage.tunisian);
  });

  test('je cherche un logement proche de l universite -> french', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      'je cherche un logement proche de l université',
    );
    expect(lang, AssistantLanguage.french);
  });

  test('n7eb logement pas cher fi kef -> mixed', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      'n7eb logement pas cher fi kef',
    );
    expect(lang, AssistantLanguage.mixed);
  });

  test('arabic script input -> tunisian or mixed', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      'نحب logement قريب fac',
    );
    expect(lang, anyOf(AssistantLanguage.tunisian, AssistantLanguage.mixed));
  });

  test('short follow-up 3lech keeps previous language', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      '3lech?',
      previousLanguage: AssistantLanguage.tunisian,
    );
    expect(lang, AssistantLanguage.tunisian);
  });

  test('short follow-up pourquoi keeps french', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage(
      'pourquoi?',
      previousLanguage: AssistantLanguage.french,
    );
    expect(lang, AssistantLanguage.french);
  });

  test('unknown input falls back to french', () {
    final lang = AssistantLanguageDetector.detectAssistantLanguage('ok');
    expect(lang, AssistantLanguage.french);
  });
}
