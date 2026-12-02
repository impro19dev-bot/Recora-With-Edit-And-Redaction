/// App identity and store links (iPhone / App Store only).
abstract final class AppConfig {
  static const String appDisplayName = 'Recora With Edit And Redaction';
  static const String appName = 'Recora With Edit And Redaction';
  static const String splashName = 'Recora With Edit And Redaction';
  static const String splashSubtitle = 'Record · Edit · Protect';
  static const String appTagline = 'Record · Edit · Protect';

  static const String appStoreSubtitle =
      'Screen recorder with Privacy Score';

  static const String packageName = 'com.screenrecorder.protect';
  static const String broadcastExtensionBundleId =
      'com.screenrecorder.protect.BroadcastExtension';
  static const String broadcastSetupUiBundleId =
      'com.screenrecorder.protect.BroadcastUploadExtensionSetupUI';
  static const String appGroupId = 'group.com.screenrecorder.protect.shared';

  /// Must be publicly readable (no login wall) before App Review.
  static const String privacyPolicyUrl =
      'https://sites.google.com/view/screen-recorder-with-redaction/home';

  static const String supportUrl =
      'https://sites.google.com/view/screen-recorder-with-redaction/home';

  static const String supportEmail = 'impro19dev@gmail.com';

  static String get supportEmailUrl => 'mailto:$supportEmail';

  static const String? appStoreId = null;

  static bool get showRateApp => appStoreId != null && appStoreId!.isNotEmpty;

  static String? get appStoreReviewUrl => showRateApp
      ? 'https://apps.apple.com/app/id$appStoreId?action=write-review'
      : null;

  static const String appVersion = '1.1.0';
}
