import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/config/theme.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/providers/auth_provider.dart';
import 'package:geonote/providers/locale_provider.dart';
import 'package:geonote/providers/messages_provider.dart';
import 'package:provider/provider.dart';

/// Taille d'un telephone (390 x 844, comme la maquette).
void usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// [child] dans l'appli, en francais par defaut ([locale] pour une autre langue).
Widget wrap(
  Widget child, {
  AuthProvider? auth,
  MessagesProvider? messages,
  Locale locale = const Locale('fr'),
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => auth ?? AuthProvider()),
      ChangeNotifierProvider(create: (_) => messages ?? MessagesProvider()),
      ChangeNotifierProvider(create: (_) => LocaleProvider()),
    ],
    child: MaterialApp(
      theme: GeoNoteTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

/// Note publique de test, a [distance] metres.
Message note(String id, {double distance = 100}) => Message(
      id: id,
      userId: 'u1',
      username: 'alice',
      content: 'texte $id',
      latitude: 50.8467,
      longitude: 4.3525,
      createdAt: DateTime(2026, 12, 8),
      distanceMeters: distance,
    );
