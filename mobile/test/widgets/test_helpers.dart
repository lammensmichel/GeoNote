import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/config/theme.dart';
import 'package:geonote/providers/auth_provider.dart';
import 'package:geonote/providers/messages_provider.dart';
import 'package:provider/provider.dart';

/// Taille d'un telephone (390 x 844, comme la maquette).
void usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Widget wrap(Widget child, {AuthProvider? auth}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>(create: (_) => auth ?? AuthProvider()),
      ChangeNotifierProvider(create: (_) => MessagesProvider()),
    ],
    child: MaterialApp(theme: GeoNoteTheme.light, home: child),
  );
}
