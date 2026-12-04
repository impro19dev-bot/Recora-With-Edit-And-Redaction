import 'dart:async';

import 'package:flutter/widgets.dart';

import 'ad_service.dart';

/// Shows an interstitial after the user goes Back from one in-app screen to
/// another (AppBar back, iOS swipe-back, or a screen's Close button).
///
/// Only full-screen page routes count: dialogs, bottom sheets and menus are
/// popup routes and are ignored, and replacing a route (e.g. splash) is not a
/// pop. The ad is delayed slightly so the page transition finishes first, and
/// it goes through [AdService.interstitial], so it is fail-open and can never
/// overlap or duplicate another ad.
class AdNavigatorObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute || previousRoute is! PageRoute) return;
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 400),
        () => AdService.instance.interstitial('back'),
      ),
    );
  }
}
