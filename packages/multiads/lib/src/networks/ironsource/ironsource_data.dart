/// ironSource (Unity LevelPlay) section of the remote config:
///
/// ```json
/// "ironsource": {
///   "app_key": "…",
///   "interId": "…",   // LevelPlay interstitial ad unit id
///   "rewardId": "…",  // LevelPlay rewarded ad unit id
///   "bannerId": "…",
///   "nativeId": ""
/// }
/// ```
class IronsourceData {
  final String appKey;
  final String bannerId;
  final String interId;
  final String rewardId;
  final String nativeId;

  IronsourceData.fromJson(Map<String, dynamic> json)
    : appKey = _str(json['app_key'] ?? json['appKey']),
      bannerId = _str(json['bannerId']),
      interId = _str(json['interId']),
      rewardId = _str(json['rewardId']),
      nativeId = _str(json['nativeId']);

  static String _str(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s == 'false' ? '' : s;
  }
}
