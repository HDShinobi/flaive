import '../services/app_log.dart';

/// Runs launch prompts in order. A failed link check counts as false,
/// and each failure is logged without blocking later prompts.
Future<void> runLaunchSequence({
  required Future<bool> Function() openedFromLink,
  required Future<void> Function() showWhatsNew,
  required Future<void> Function() requestNotifications,
  required Future<void> Function() checkForUpdate,
}) async {
  Future<T?> attempt<T>(String name, Future<T> Function() step) async {
    try {
      return await step();
    } catch (e) {
      AppLog.instance.add(LogLevel.warning, 'Launch', '$name failed: $e');
      return null;
    }
  }

  final linked = await attempt('openedFromLink', openedFromLink) ?? false;
  if (!linked) await attempt('showWhatsNew', showWhatsNew);
  await attempt('requestNotifications', requestNotifications);
  await attempt('checkForUpdate', checkForUpdate);
}
