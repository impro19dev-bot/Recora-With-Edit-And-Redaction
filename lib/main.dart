import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config/app_config.dart';
import 'controllers/recording_status_controller.dart';
import 'controllers/theme_controller.dart';
import 'screens/splash/splash_screen.dart';
import 'services/ad_navigator_observer.dart';
import 'services/ad_service.dart';
import 'theme/app_theme.dart';
import 'widgets/global_recording_indicator.dart';

final themeController = ThemeController();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Fire-and-forget: ads load in the background and never delay app startup.
  unawaited(AdService.instance.start());

  await themeController.load();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ShRecApp());
}

class ShRecApp extends StatelessWidget {
  const ShRecApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ThemeScope(
      controller: themeController,
      child: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return MaterialApp(
            title: AppConfig.appDisplayName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeController.themeMode,
            navigatorObservers: [AdNavigatorObserver()],
            builder: (context, child) {
              return Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  GlobalRecordingIndicator(
                    controller: recordingStatusController,
                  ),
                ],
              );
            },
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
