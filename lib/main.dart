import 'dart:async';
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:carify/app/app.bottomsheets.dart';
import 'package:carify/app/app.dialogs.dart';
import 'package:carify/app/app.locator.dart';
import 'package:carify/services/shareprefs_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:stacked_services/stacked_services.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:carify/app/app.router.dart';

import 'firebase_options.dart';

Future<void> main() async {
  // Surface uncaught zone + Flutter errors directly to the browser console so
  // a silent boot failure (white/empty screen) is debuggable in DevTools.
  FlutterError.onError = (FlutterErrorDetails details) {
    debugPrint('FlutterError: ${details.exceptionAsString()}');
    debugPrint('${details.stack}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('Uncaught zone error: $error');
    debugPrint('$stack');
    return true;
  };

  WidgetsFlutterBinding.ensureInitialized();
  debugPrint('main: WidgetsFlutterBinding ready');

  // Show widget build errors on-screen instead of an empty grey rectangle so
  // a build failure in any route is immediately visible.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFF0A0F25),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Text(
            'Build error:\n${details.exceptionAsString()}\n\n${details.stack}',
            style: const TextStyle(color: Colors.white, fontFamily: 'monospace'),
          ),
        ),
      ),
    );
  };

  // Firebase core init. If options/config are bad we still want to render
  // the UI, so errors only kill identity — never the app.
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);

    // On web, Firebase Auth persists session state to IndexedDB by default.
    // On some mobile browsers (storage partitioning / blocked or slow IDB)
    // that write can hang, making signInWithEmailAndPassword never resolve —
    // which froze the login spinner on mobile while desktop worked fine.
    // localStorage (Persistence.LOCAL) is synchronous and reliable on mobile.
    // Guarded + time-boxed so it can never block first paint.
    try {
      await FirebaseAuth.instance
          .setPersistence(Persistence.LOCAL)
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('setPersistence(LOCAL) failed/timed out: $e');
    }
  } catch (e) {
    debugPrint('Firebase.initializeApp failed: $e');
  }

  try {
    await setupLocator();
  } catch (e) {
    debugPrint('setupLocator failed: $e');
  }

  // Preload SharedPreferences so the service's synchronous readString API
  // returns up-to-date values from the very first widget build. Cap with a
  // timeout so a hung plugin can never block the first paint.
  try {
    await locator<ShareprefsService>()
        .init()
        .timeout(const Duration(seconds: 2), onTimeout: () {
      debugPrint('ShareprefsService.init timed out — continuing');
    });
  } catch (e) {
    debugPrint('ShareprefsService.init failed: $e');
  }

  setupDialogUi();
  setupBottomSheetUi();
  Animate.restartOnHotReload = true;

  // Fire-and-forget orientation request: this is a no-op on web but on
  // some platforms its Future has been observed to never complete, so we
  // must NOT gate runApp() behind it.
  unawaited(SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp]));

  debugPrint('main: calling runApp');
  runApp(const MainApp());
  debugPrint('main: runApp returned');
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      initialRoute: Routes.loginView,
      onGenerateRoute: StackedRouter().onGenerateRoute,
      navigatorKey: StackedService.navigatorKey,
      theme: FlexThemeData.light(
        scheme: FlexScheme.redWine,
        surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
        blendLevel: 7,
        subThemesData: const FlexSubThemesData(
          blendOnLevel: 10,
          blendOnColors: false,
          useMaterial3Typography: true,
          useM2StyleDividerInM3: true,
          alignedDropdown: true,
          useInputDecoratorThemeInDialogs: true,
        ),
        visualDensity: FlexColorScheme.comfortablePlatformDensity,
        useMaterial3: true,
        swapLegacyOnMaterial3: true,
        fontFamily: GoogleFonts.notoSans().fontFamily,
      ),
      darkTheme: FlexThemeData.dark(
        surface: const Color(0xff0F1A3C),
        scheme: FlexScheme.flutterDash,
        surfaceMode: FlexSurfaceMode.levelSurfacesLowScaffold,
        blendLevel: 5,
        subThemesData: const FlexSubThemesData(
          blendOnLevel: 5,
          useMaterial3Typography: true,
          useM2StyleDividerInM3: true,
          alignedDropdown: true,
          useInputDecoratorThemeInDialogs: true,
        ),
        visualDensity: FlexColorScheme.comfortablePlatformDensity,
        useMaterial3: true,
        swapLegacyOnMaterial3: true,
        fontFamily: GoogleFonts.roboto().fontFamily,
      ),
      themeMode: ThemeMode.dark,
      navigatorObservers: [
        StackedService.routeObserver,
      ],
    );
  }
}
