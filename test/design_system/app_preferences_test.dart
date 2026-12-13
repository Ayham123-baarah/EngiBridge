import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:engibridge/design_system/engi_theme.dart';
import 'package:engibridge/l10n/engi_localization.dart';
import 'package:engibridge/services/app_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('preferences restore from device storage and ignore unsupported language', () async {
    FlutterSecureStorage.setMockInitialValues({
      'engibridge.ui.language': 'ar',
      'engibridge.ui.theme': 'dark',
    });
    final preferences = AppPreferences();
    await preferences.restore();
    expect(preferences.locale, const Locale('ar'));
    expect(preferences.themeMode, ThemeMode.dark);
    preferences.setLanguage('fr');
    expect(preferences.locale, const Locale('ar'));
    preferences.dispose();
  });

  testWidgets('switching language and appearance retains the current route and field', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final preferences = AppPreferences();
    await tester.pumpWidget(ListenableBuilder(listenable: preferences, builder: (_, _) =>
      MaterialApp(
        locale: preferences.locale,
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: EngiTheme.light,
        darkTheme: EngiTheme.dark,
        themeMode: preferences.themeMode,
        home: const Scaffold(body: Column(children: [
          EngiText('Marketplace', key: ValueKey('translated-title')),
          TextField(key: ValueKey('retained-input')),
        ])),
      ),
    ));
    await tester.pumpAndSettle();
    final title = find.byKey(const ValueKey('translated-title'));
    final field = find.byKey(const ValueKey('retained-input'));
    expect(find.text('Marketplace'), findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.ltr);
    await tester.enterText(field, 'Arduino Uno');
    preferences.setLanguage('ar');
    preferences.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(find.text('سوق القطع'), findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.rtl);
    expect(Theme.of(tester.element(title)).brightness, Brightness.dark);
    expect(find.text('Arduino Uno'), findsOneWidget);
    preferences.setLanguage('en');
    preferences.setThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expect(find.text('Marketplace'), findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.ltr);
    expect(Theme.of(tester.element(title)).brightness, Brightness.light);
    expect(find.text('Arduino Uno'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    preferences.dispose();
  });
}
