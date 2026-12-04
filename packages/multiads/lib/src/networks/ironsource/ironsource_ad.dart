import 'dart:async';

import 'package:flutter/material.dart';
import 'package:unity_levelplay_mediation/unity_levelplay_mediation.dart';

import '../../core/ad_callbacks.dart';
import '../../core/ads_base.dart';
import '../../core/log.dart';
import 'ironsource_data.dart';

/// ironSource / Unity LevelPlay network (interstitial + rewarded).
///
/// LevelPlay has no App Open format, so [loadAppOpenAd] is a no-op. Banner and
/// native are not used by this app either.
///
/// Behaviour matches the other networks so the app-level gate keeps working:
/// * Readiness is tracked from listener callbacks, so `show…` can decide
///   synchronously. When no ad is ready the completion callback fires
///   immediately (fail-open) and a reload is started.
/// * The SDK is initialised without blocking the caller; loads requested
///   before init completes are queued and run on init success.
class IronsourceAD extends Ads {
  IronsourceAD(this._data);

  final IronsourceData _data;

  bool _initStarted = false;
  bool _initialized = false;
  bool _initFailed = false;

  LevelPlayInterstitialAd? _inter;
  bool _interReady = false;
  bool _interLoading = false;
  bool _wantInter = false;
  int _interRetry = 0;

  LevelPlayRewardedAd? _reward;
  bool _rewardReady = false;
  bool _rewardLoading = false;
  bool _wantReward = false;
  int _rewardRetry = 0;
  Function? _onRewardDone;

  // ─── Init ────────────────────────────────────────────────────────────────

  @override
  Future<void> init() async {
    if (_initStarted) return;
    if (_data.appKey.isEmpty) {
      Log.log('ironSource >> no app_key in config, skipping init');
      return;
    }
    _initStarted = true;
    try {
      // No consent flow exists in this app, so never opt the user in: no GDPR
      // consent, and treat as a CCPA "do not sell". Must be set before init.
      // ignore: deprecated_member_use
      await LevelPlay.setConsent(false);
      await LevelPlayPrivacySettings.setCCPA(true);
      if (Log.enabled) {
        unawaited(LevelPlay.setAdaptersDebug(true));
      }
      await LevelPlay.init(
        initRequest: LevelPlayInitRequest.builder(_data.appKey).build(),
        initListener: _InitListener(
          onSuccess: _onInitSuccess,
          onFailed: (code, message) {
            _initFailed = true;
            Log.log('ironSource >> init failed ($code): $message');
          },
        ),
      );
    } catch (e) {
      _initFailed = true;
      Log.log('ironSource >> init error: $e');
    }
  }

  void _onInitSuccess() {
    _initialized = true;
    Log.log('ironSource >> init success');
    if (_wantInter) {
      _wantInter = false;
      unawaited(loadInterstitialAd());
    }
    if (_wantReward) {
      _wantReward = false;
      unawaited(loadRewardAd());
    }
  }

  bool get _usable => _initStarted && !_initFailed;

  // ─── App open (not offered by LevelPlay) ─────────────────────────────────

  @override
  Future<void> loadAppOpenAd() async {}

  @override
  bool showAdIfAvailableOpenAds() => false;

  // ─── Interstitial ────────────────────────────────────────────────────────

  @override
  bool get isInterstitialAdReady => _interReady;

  @override
  Future<void> loadInterstitialAd() async {
    if (_data.interId.isEmpty || !_usable) return;
    if (!_initialized) {
      _wantInter = true;
      return;
    }
    if (_interReady || _interLoading) return;
    _interLoading = true;
    try {
      _inter ??= LevelPlayInterstitialAd(adUnitId: _data.interId)
        ..setListener(_InterListener(this));
      await _inter!.loadAd();
    } catch (e) {
      _interLoading = false;
      Log.log('ironSource >> interstitial load error: $e');
    }
  }

  @override
  void showInterstitialAd() {
    final ad = _inter;
    if (!_interReady || ad == null) {
      Log.log('ironSource >> interstitial not ready');
      unawaited(loadInterstitialAd());
      _finishInterstitial();
      return;
    }
    _interReady = false;
    isInterShowed = true;
    ad.showAd().catchError((Object e) {
      Log.log('ironSource >> interstitial show error: $e');
      _onInterClosed();
    });
  }

  void _finishInterstitial() {
    isInterShowed = false;
    final done = AdCallbacks.onInterstitialDismissed;
    AdCallbacks.onInterstitialDismissed = null;
    done?.call();
  }

  void _onInterLoaded() {
    _interLoading = false;
    _interReady = true;
    _interRetry = 0;
    Log.log('ironSource >> interstitial loaded');
  }

  void _onInterLoadFailed(LevelPlayAdError error) {
    _interLoading = false;
    _interReady = false;
    Log.log('ironSource >> interstitial load failed: ${error.errorMessage}');
    if (_interRetry >= 4) return;
    _interRetry++;
    Future<void>.delayed(
      Duration(seconds: 2 << _interRetry),
      loadInterstitialAd,
    );
  }

  void _onInterClosed() {
    _interReady = false;
    _finishInterstitial();
    unawaited(loadInterstitialAd());
  }

  // ─── Rewarded ────────────────────────────────────────────────────────────

  @override
  bool get isRewardedAdReady => _rewardReady;

  @override
  Future<void> loadRewardAd() async {
    if (_data.rewardId.isEmpty || !_usable) return;
    if (!_initialized) {
      _wantReward = true;
      return;
    }
    if (_rewardReady || _rewardLoading) return;
    _rewardLoading = true;
    try {
      _reward ??= LevelPlayRewardedAd(adUnitId: _data.rewardId)
        ..setListener(_RewardListener(this));
      await _reward!.loadAd();
    } catch (e) {
      _rewardLoading = false;
      Log.log('ironSource >> rewarded load error: $e');
    }
  }

  @override
  void showRewardAd(Function rewarded) {
    final ad = _reward;
    if (!_rewardReady || ad == null) {
      Log.log('ironSource >> rewarded not ready');
      unawaited(loadRewardAd());
      rewarded();
      return;
    }
    _rewardReady = false;
    _onRewardDone = rewarded;
    ad.showAd().catchError((Object e) {
      Log.log('ironSource >> rewarded show error: $e');
      _onRewardClosed();
    });
  }

  void _onRewardLoaded() {
    _rewardLoading = false;
    _rewardReady = true;
    _rewardRetry = 0;
    Log.log('ironSource >> rewarded loaded');
  }

  void _onRewardLoadFailed(LevelPlayAdError error) {
    _rewardLoading = false;
    _rewardReady = false;
    Log.log('ironSource >> rewarded load failed: ${error.errorMessage}');
    if (_rewardRetry >= 4) return;
    _rewardRetry++;
    Future<void>.delayed(Duration(seconds: 2 << _rewardRetry), loadRewardAd);
  }

  /// Fires on close and on display failure; the app continues either way
  /// (same contract as the AdMob/AppLovin adapters).
  void _onRewardClosed() {
    _rewardReady = false;
    final done = _onRewardDone;
    _onRewardDone = null;
    done?.call();
    unawaited(loadRewardAd());
  }

  // ─── Banner / native (unused) ────────────────────────────────────────────

  @override
  Future<void> loadBannerAd(Function? onLoaded, Key key) async {}

  @override
  Widget getBannerAdWidget(Key key) => const SizedBox.shrink();

  @override
  Future<void> disposeBanner(Key key) async {}

  @override
  Future<void> loadNativeAd(
    Function? onLoaded,
    Key key,
    dynamic templateType,
  ) async {}

  @override
  Widget getNativeAdWidget(Key key, double height) => const SizedBox.shrink();

  @override
  Future<void> disposeNative(Key key) async {}
}

// ─── Listeners ───────────────────────────────────────────────────────────────

class _InitListener implements LevelPlayInitListener {
  _InitListener({required this.onSuccess, required this.onFailed});

  final void Function() onSuccess;
  final void Function(int code, String message) onFailed;

  @override
  void onInitSuccess(LevelPlayConfiguration configuration) => onSuccess();

  @override
  void onInitFailed(LevelPlayInitError error) =>
      onFailed(error.errorCode, error.errorMessage);
}

class _InterListener implements LevelPlayInterstitialAdListener {
  _InterListener(this._ad);

  final IronsourceAD _ad;

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) => _ad._onInterLoaded();

  @override
  void onAdLoadFailed(LevelPlayAdError error) => _ad._onInterLoadFailed(error);

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {}

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {
    Log.log('ironSource >> interstitial displayed');
  }

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) {
    Log.log('ironSource >> interstitial display failed: ${error.errorMessage}');
    _ad._onInterClosed();
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {}

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) => _ad._onInterClosed();
}

class _RewardListener implements LevelPlayRewardedAdListener {
  _RewardListener(this._ad);

  final IronsourceAD _ad;

  @override
  void onAdLoaded(LevelPlayAdInfo adInfo) => _ad._onRewardLoaded();

  @override
  void onAdLoadFailed(LevelPlayAdError error) => _ad._onRewardLoadFailed(error);

  @override
  void onAdInfoChanged(LevelPlayAdInfo adInfo) {}

  @override
  void onAdDisplayed(LevelPlayAdInfo adInfo) {
    Log.log('ironSource >> rewarded displayed');
  }

  @override
  void onAdDisplayFailed(LevelPlayAdError error, LevelPlayAdInfo adInfo) {
    Log.log('ironSource >> rewarded display failed: ${error.errorMessage}');
    _ad._onRewardClosed();
  }

  @override
  void onAdClicked(LevelPlayAdInfo adInfo) {}

  @override
  void onAdClosed(LevelPlayAdInfo adInfo) => _ad._onRewardClosed();

  @override
  void onAdRewarded(LevelPlayReward reward, LevelPlayAdInfo adInfo) {
    Log.log('ironSource >> rewarded earned');
  }
}
