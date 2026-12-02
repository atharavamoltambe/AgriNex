import 'dart:async';

import 'package:flutter/material.dart';
import 'package:beej2bazaar_mobile/l10n/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'core/router/app_router.dart';
import 'data/repositories/auth_controller.dart';
import 'data/repositories/offline_sync_repository.dart';
import 'data/services/api_client.dart';
import 'data/services/secure_token_storage.dart';
import 'ui/core/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final tokenStorage = SecureTokenStorage();
  final apiClient = ApiClient(tokenStorage: tokenStorage);
  final authController = AuthController(apiClient: apiClient, tokenStorage: tokenStorage);
  final syncRepo = OfflineSyncRepository(apiClient: apiClient);

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: tokenStorage),
        Provider.value(value: apiClient),
        ChangeNotifierProvider.value(value: authController),
        ChangeNotifierProvider.value(value: syncRepo),
      ],
      child: AgrinexApp(authController: authController),
    ),
  );

  unawaited(authController.initialize());
  syncRepo.startConnectivityListener();
}

class AgrinexApp extends StatefulWidget {
  const AgrinexApp({super.key, required this.authController});
  final AuthController authController;

  @override
  State<AgrinexApp> createState() => _AgrinexAppState();
}

class _AgrinexAppState extends State<AgrinexApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = buildAppRouter(widget.authController);
  }

  @override
  Widget build(BuildContext context) {
    final localeCode = context.watch<AuthController>().localeCode;

    return MaterialApp.router(
      title: 'Agrinex',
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
      routerConfig: _router,
    );
  }
}
