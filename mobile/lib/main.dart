import 'package:flutter/material.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/router/app_router.dart';
import 'data/repositories/auth_controller.dart';
import 'data/repositories/offline_sync_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/secure_token_storage.dart';
import 'ui/core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = SecureTokenStorage();
  final apiClient = ApiClient(tokenStorage: tokenStorage);
  final authController = AuthController(apiClient: apiClient, tokenStorage: tokenStorage);
  final syncRepo = OfflineSyncRepository(apiClient: apiClient);

  await authController.initialize();
  syncRepo.startConnectivityListener();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: tokenStorage),
        Provider.value(value: apiClient),
        ChangeNotifierProvider.value(value: authController),
        ChangeNotifierProvider.value(value: syncRepo),
      ],
      child: Beej2BazaarApp(authController: authController),
    ),
  );
}

class Beej2BazaarApp extends StatelessWidget {
  const Beej2BazaarApp({super.key, required this.authController});
  final AuthController authController;

  @override
  Widget build(BuildContext context) {
    final localeCode = context.watch<AuthController>().localeCode;
    final router = buildAppRouter(authController);

    return MaterialApp.router(
      title: 'Beej2Bazaar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      locale: Locale(localeCode),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('mr'),
      ],
      routerConfig: router,
    );
  }
}
