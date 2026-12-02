import 'app_config.dart';

/// Shared capture instructions (Settings help, Record tab copy).
abstract final class RecordingHelpContent {
  static const String iosSteps =
      '• Start Recording opens Apple’s broadcast picker for full-device capture.\n\n'
      '• After Start Broadcast, you can leave ${AppConfig.appDisplayName} — '
      'recording continues on the home screen and in other apps.\n\n'
      '• Choose a quality preset first (High / Standard / Efficient) — these change '
      'real encode settings in the broadcast extension.\n\n'
      '• Turn Microphone ON in Apple’s broadcast sheet for voice.\n\n'
      '• Stop using the red status bar or Control Center (not by closing the app).\n\n'
      '• Reopen ${AppConfig.appDisplayName} to import the clip. Optionally review '
      'privacy before sharing.\n\n'
      '• In-app capture only records this app and stops when you leave — use it only '
      'for quick demos inside ${AppConfig.appDisplayName}.';

  static const String iosHowToStart =
      'Tap Start Recording. After the countdown, Apple’s broadcast menu appears. '
      'Turn Microphone ON for audio, select ${AppConfig.appDisplayName}, then '
      'Start Broadcast. You can leave the app; capture keeps running.';

  static const String iosHowToStop =
      'While capturing, stop using the red status bar or Screen Broadcast in Control Center — '
      'closing ${AppConfig.appDisplayName} does not stop a full-device broadcast. '
      'Then reopen ${AppConfig.appDisplayName} so the clip can import to Photos.';

  static const String simulatorNote =
      'The iOS Simulator cannot access ReplayKit. Install on a physical iPhone to record.';
}
