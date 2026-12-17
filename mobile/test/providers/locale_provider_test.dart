import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/providers/locale_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('resolveAppLocale', () {
    test('prend la premiere langue connue du telephone', () {
      expect(resolveAppLocale(const [Locale('nl', 'BE')]), const Locale('nl'));
      expect(resolveAppLocale(const [Locale('fr', 'BE'), Locale('en')]), const Locale('fr'));
      expect(resolveAppLocale(const [Locale('de', 'BE'), Locale('nl')]), const Locale('nl'));
    });

    test('anglais si aucune langue connue', () {
      expect(resolveAppLocale(const [Locale('de', 'DE')]), const Locale('en'));
      expect(resolveAppLocale(const []), const Locale('en'));
      expect(resolveAppLocale(null), const Locale('en'));
    });
  });

  group('LocaleProvider', () {
    test('suit le telephone par defaut', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LocaleProvider();
      await provider.init();
      expect(provider.locale, isNull);
    });

    test('garde la langue choisie sur l\'appareil', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LocaleProvider();
      var notified = 0;
      provider.addListener(() => notified++);

      await provider.setLanguage('nl');
      expect(provider.locale, const Locale('nl'));
      expect(notified, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(LocaleProvider.prefsKey), 'nl');

      final reopened = LocaleProvider();
      await reopened.init();
      expect(reopened.locale, const Locale('nl'));

      await provider.setLanguage(null);
      expect(provider.locale, isNull);
      expect(prefs.getString(LocaleProvider.prefsKey), isNull);
    });

    test('ignore une langue inconnue', () async {
      SharedPreferences.setMockInitialValues({LocaleProvider.prefsKey: 'de'});
      final provider = LocaleProvider();
      await provider.init();
      expect(provider.locale, isNull);

      await provider.setLanguage('de');
      expect(provider.locale, isNull);
    });
  });
}
