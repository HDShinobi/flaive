import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  bool claim() {
    if (_claimed) return false;
    _claimed = true;
    return true;
  }
}

final whatsNewLaunchClaimProvider = Provider<WhatsNewLaunchClaim>(
  (_) => WhatsNewLaunchClaim(),
);
