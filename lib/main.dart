import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:task_tracker/presentation/providers/task_provider.dart';

import 'core/routes/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/localization/app_localizations.dart';
import 'core/services/storage_service.dart';
import 'core/services/notification_service.dart';
import 'core/constants/app_constants.dart';

import 'core/utils/exception_handling/effect_listener.dart';
import 'firebase_options.dart';
import 'presentation/providers/auth_provider.dart';
import 'presentation/providers/theme_provider.dart';
import 'presentation/providers/locale_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // ✅ Initialize Storage (only once, at app start)
  await StorageService().initialize();

  // ✅ Initialize Notifications
  await NotificationService.initialize();

  // Set system UI overlay style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Set preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        // Theme Provider
        ChangeNotifierProvider(
          create: (_) {
            final provider = ThemeProvider();
            unawaited(
              provider.initialize().catchError((Object e) {
                debugPrint('ThemeProvider init error: $e');
              }),
            );
            return provider;
          },
        ),

        // Locale Provider
        ChangeNotifierProvider(
          create: (_) {
            final provider = LocaleProvider();
            unawaited(
              provider.initialize().catchError((Object e) {
                debugPrint('LocaleProvider init error: $e');
              }),
            );
            return provider;
          },
        ),

        // Auth Provider
        ChangeNotifierProvider(
          create: (_) {
            final provider = AuthProvider();
            unawaited(
              provider.initialize().catchError((Object e) {
                debugPrint('AuthProvider init error: $e');
              }),
            );
            return provider;
          },
          lazy: false, // This forces the provider to instantiate immediately
        ),

        ChangeNotifierProvider(
          create: (_) {
            final provider = TaskProvider();
            unawaited(
              provider.initialize().catchError((Object e) {
                debugPrint('TaskProvider init error: $e');
              }),
            );
            return provider;
          },
        ),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeProvider, localeProvider, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: AppConstants.appName,
            // restorationScopeId: 'app',

            // Theme
            theme: AppTheme.getLightTheme(context),
            darkTheme: AppTheme.getDarkTheme(context),
            themeMode: themeProvider.themeMode,

            // Localization
            locale: localeProvider.locale,
            supportedLocales: LocaleProvider.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // ✨ Use onGenerateRoute
            onGenerateRoute: AppRoutes.generateRoute,
            initialRoute: AppRoutes.splash,
            // 🔥 builder wraps the entire Navigator tree.
            //  This makes GlobalEffectListener available everywhere.
            builder: (context, child) {
              // Calculate responsive text scale factor
              final mediaQueryData = MediaQuery.of(context);
              final screenWidth = mediaQueryData.size.width;
              double textScaleFactor = 0.8;

              if (screenWidth >= 600) {
                // Tablet portrait or landscape
                textScaleFactor = 1.5;
              } else if (screenWidth <= 360) {
                // Small phones
                textScaleFactor = 0.6;
              }
              return MediaQuery(
                data: mediaQueryData.copyWith(
                  textScaler: TextScaler.linear(textScaleFactor),
                ),
                child: GlobalEffectListener(child: child!),
              );
            },
          );
        },
      ),
    );
  }
}
