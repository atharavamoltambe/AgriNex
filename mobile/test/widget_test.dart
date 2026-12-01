import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:beej2bazaar_mobile/data/repositories/auth_controller.dart';
import 'package:beej2bazaar_mobile/data/services/api_client.dart';
import 'package:beej2bazaar_mobile/data/services/secure_token_storage.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:beej2bazaar_mobile/ui/features/auth/login_screen.dart';

void main() {
  testWidgets('LoginScreen renders farmer login and language selector', (tester) async {
    final storage = SecureTokenStorage();
    final api = ApiClient(tokenStorage: storage);
    final auth = AuthController(apiClient: api, tokenStorage: storage);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: api),
          ChangeNotifierProvider.value(value: auth),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Agrinex'), findsOneWidget);
    expect(find.text('Farmer Login'), findsOneWidget);
    expect(find.text('Send OTP'), findsOneWidget);
  });
}
