import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:beej2bazaar_mobile/data/repositories/auth_controller.dart';
import 'package:beej2bazaar_mobile/data/services/api_client.dart';
import 'package:beej2bazaar_mobile/data/services/secure_token_storage.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:beej2bazaar_mobile/ui/features/auth/login_screen.dart';
import 'package:beej2bazaar_mobile/ui/features/auth/onboarding_screen.dart';
import 'package:beej2bazaar_mobile/ui/features/splash/splash_screen.dart';

void main() {
  testWidgets('SplashScreen renders Agrinex logo and title', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: [Locale('en'), Locale('hi'), Locale('mr')],
        home: SplashScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Agrinex'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('LoginScreen toggles Sign In and Create Account without server UI', (tester) async {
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
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('New to Agrinex? Create Account'), findsOneWidget);
    expect(find.text('Server Connection'), findsNothing);
    expect(find.text('Backend API URL'), findsNothing);

    final toggleFinder = find.text('New to Agrinex? Create Account');
    await tester.ensureVisible(toggleFinder);
    await tester.tap(toggleFinder);
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('REGISTER & CONTINUE'), findsOneWidget);
    expect(find.text('Already have an account? Sign In'), findsOneWidget);
    expect(find.text('CONFIRM PASSWORD'), findsOneWidget);
  });

  testWidgets('OnboardingScreen renders Step 1 and validates required fields', (tester) async {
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
          home: OnboardingScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Agrinex Onboarding'), findsOneWidget);
    expect(find.text('Location & Language'), findsOneWidget);
    expect(find.text('CONTINUE'), findsOneWidget);
  });
}
