import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridable in tests.
final readAppVersionProvider = Provider<Future<String> Function()>(
  (_) => () async => (await PackageInfo.fromPlatform()).version,
);

class WhatsNewStore {
  static const key = 'whats_new_last_seen';

  Future<String?> lastSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  Future<void> markSeen(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, version);
  }
}

final whatsNewStoreProvider = Provider<WhatsNewStore>((_) => WhatsNewStore());

class WhatsNewLaunchClaim {
  bool _claimed = false;

  /// True the first time it is called in a process, false afterwards.
  bool claim() {
    if (_claimed) return false;
    _claimed = true;
    return true;
  }
}

final whatsNewLaunchClaimProvider = Provider<WhatsNewLaunchClaim>(
  (_) => WhatsNewLaunchClaim(),
);

class WhatsNewSheetRoute {
  Route<void>? _route;

  Future<void> push(NavigatorState navigator, Route<void> route) async {
    _route = route;
    try {
      await navigator.push(route);
    } finally {
      if (identical(_route, route)) _route = null;
    }
  }

  void removeIfActive() {
    final route = _route;
    if (route != null && route.isActive) {
      route.navigator?.removeRoute(route);
    }
  }
}

final whatsNewSheetRouteProvider = Provider<WhatsNewSheetRoute>(
  (_) => WhatsNewSheetRoute(),
);
