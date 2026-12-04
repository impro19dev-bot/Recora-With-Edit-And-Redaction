/// Central consent policy for `multiads`.
///
/// Why this file intentionally has **no** `app_tracking_transparency` import.
///
/// An earlier revision of this file imported:
/// `package:app_tracking_transparency/app_tracking_transparency.dart`.
///
/// Neither the app root `pubspec.yaml` nor `packages/multiads/pubspec.yaml`
/// declares `app_tracking_transparency`, so the analyzer reported:
/// "Target of URI doesn't exist:
/// 'package:app_tracking_transparency/app_tracking_transparency.dart'".
///
/// The dependency was not added as the fix, because this app has no App
/// Tracking Transparency prompt **by design**:
///
/// * `ios/Runner/PrivacyInfo.xcprivacy` sets `NSPrivacyTracking = false` and
///   warns not to flip it without adding an ATT prompt.
/// * `ios/Runner/Info.plist` has no `NSUserTrackingUsageDescription`.
/// * `lib/services/ad_service.dart` keeps Facebook/Meta tracking off and
///   strips the tracking-declaring Facebook network from every placement.
/// * `applovin_ad.dart` / `ironsource_ad.dart` never opt the user in (no GDPR
///   consent, CCPA "do not sell").
///
/// Adding the tracking package (and prompting for authorization) would
/// contradict those documents and the privacy tests. Removing the broken
/// URI is the correct URI fix.
///
/// Behaviour — fail-open, never throws:
///
/// * Tracking is never authorized ([isTrackingAuthorized] is always `false`).
/// * Only non-personalized ads are allowed ([allowsPersonalizedAds]).
/// * GDPR consent is never granted ([hasGdprConsent]); CCPA "do not sell"
///   is always set ([isDoNotSell]).
/// * [init] is a no-op and [requestTrackingAuthorization] resolves
///   immediately without showing any prompt.
///
/// To add a real ATT prompt in future, add `app_tracking_transparency` to
/// `packages/multiads/pubspec.yaml`, add the usage-description key to
/// `Info.plist`, flip `NSPrivacyTracking`, and only then update this file.
class ConsentManager {
  const ConsentManager._();

  /// Shared instance. Every network reads the same policy from here.
  static const ConsentManager instance = ConsentManager._();

  /// Whether tracking is authorized. Always `false` in this app (no prompt).
  bool get isTrackingAuthorized => false;

  /// Whether personalized ads are allowed. Always `false`; ads are
  /// non-personalized only.
  bool get allowsPersonalizedAds => false;

  /// Whether GDPR consent has been granted. Always `false`; no consent flow
  /// exists, so networks are never opted in.
  bool get hasGdprConsent => false;

  /// Whether CCPA "do not sell" is set. Always `true`.
  bool get isDoNotSell => true;

  /// Applies the policy before any ad network is initialized.
  /// No-op today; kept so callers have an explicit, awaitable hook.
  /// Never throws.
  Future<void> init() async {}

  /// Reports the tracking-authorization state without prompting.
  /// Always resolves to `false` (not authorized) by design.
  /// Never throws. Callers must not show a prompt based on this.
  Future<bool> requestTrackingAuthorization() async => false;

  /// Records a GDPR consent decision. The current app has no consent flow,
  /// so this deliberately ignores the value and keeps [hasGdprConsent]
  /// `false` until a real flow (and its persistence) is added.
  /// Never throws.
  Future<void> setGdprConsent(bool value) async {
    // Intentionally ignored — see class doc. Kept so the policy API is
    // explicit and future consent work has a single place to land.
  }
}
