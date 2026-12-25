import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import '../l10n/app_localizations.dart';
import '../models/whats_new.dart';
import '../providers/download_queue_provider.dart';
import '../providers/extensions_provider.dart';
import '../providers/onboarding_provider.dart';
import '../providers/search_provider.dart';
import '../providers/whats_new_provider.dart';
import '../services/app_log.dart';
import '../services/backend_bridge.dart';
import '../services/update_checker.dart';
import '../theme/app_tokens.dart';
import '../util/launch_sequence.dart';
import '../utils/extension_auth_launcher.dart';
import '../utils/extension_verification_coordinator.dart';
import '../vendor/spotiflac/share_intent_service.dart';
import '../utils/import_link.dart';
import 'cover_art.dart';
import 'floating_nav_bar.dart';
import 'update_dialog.dart';
import 'wave_progress.dart';
import 'whats_new_sheet.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  StreamSubscription<String>? _shareSub;
  StreamSubscription<ExtensionSessionGrantEvent>? _grantSub;
  // Nudges the user with the challenge link if verification is still pending
  // after a delay; cancelled once a grant arrives or the shell is disposed.
  Timer? _verificationHelpTimer;
  String? _handledInitialUrl;
  bool _receivedGrant = false;
  bool _handledSharedUrl = false;

  // Opens the browser challenge for the extension a failed download actually
  // needs (backend-reported, not the user-chosen source), throttles duplicate
  // tabs, expires abandoned challenges, and auto-retries after a grant.
  late final ExtensionVerificationCoordinator _verification =
      ExtensionVerificationCoordinator(
    openVerification: _openVerification,
    retryItem: (itemId) =>
        ref.read(downloadQueueProvider.notifier).retry(itemId),
  );

  @override
  void initState() {
    super.initState();
    ref.listenManual<List<DownloadEntry>>(
      downloadQueueProvider,
      _verification.onQueueChanged,
    );
    _grantSub = ref
        .read(backendBridgeProvider)
        .extensionSessionGrantEvents
        .listen(_onSessionGrantCompleted);

    final svc = ShareIntentService();
    final initialLink = svc.initialize().then((_) {
      if (!mounted) return false;
      final pending = svc.consumePendingUrl();
      if (pending != null) {
        _handledInitialUrl = pending;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleSharedUrl(pending);
        });
      }
      return pending != null;
    }).catchError((Object error) {
      AppLog.instance.add(
        LogLevel.warning,
        'Launch',
        'openedFromLink failed: $error',
      );
      return false;
    });
    _shareSub = svc.sharedUrlStream.listen((url) {
      if (!mounted) return;
      if (url == _handledInitialUrl) {
        _handledInitialUrl = null;
        return; // skip: already handled as pending URL
      }
      _handleSharedUrl(url);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(runLaunchSequence(
        openedFromLink: () async => await initialLink || _receivedGrant,
        showWhatsNew: _maybeShowWhatsNew,
        requestNotifications: _maybeRequestNotificationPermission,
        checkForUpdate: _maybeCheckForUpdate,
      ));
    });
  }

  Future<void> _maybeShowWhatsNew() async {
    if (!mounted || !ref.read(whatsNewLaunchClaimProvider).claim()) return;
    final version = await ref.read(readAppVersionProvider)();
    if (!mounted) return;
    final lastSeen = await ref.read(whatsNewStoreProvider).lastSeen();
    if (!mounted) return;
    final entry = whatsNewToShow(
      version: version,
      onboardingSeen: ref.read(onboardingSeenProvider),
      lastSeen: lastSeen,
    );
    if (entry == null || _handledSharedUrl || _receivedGrant) return;

    await showWhatsNew(context, ref, entry);
  }

  Future<void> _maybeCheckForUpdate() async {
    final info = await UpdateChecker().checkForUpdate();
    if (!mounted || info == null) return;
    await showUpdateDialog(context, info);
  }

  /// Best-effort: notification permission (Android 13+) lets the background
  /// download service show progress. Downloads still work without it.
  Future<void> _maybeRequestNotificationPermission() async {
    final status = await Permission.notification.status;
    if (!status.isGranted) {
      await Permission.notification.request();
    }
  }

  Future<VerificationOpening> _openVerification(String extensionId) async {
    final bridge = ref.read(backendBridgeProvider);
    Uri? authUri;
    final result = await openPendingExtensionVerification(
      bridge,
      extensionId,
      onAuthUri: (uri) => authUri = uri,
    );
    if (!mounted) return result;
    final t = AppLocalizations.of(context);
    if (result.opened) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t.extensionVerificationOpened)));
      // If the grant hasn't arrived after a while, offer the link manually.
      _verificationHelpTimer?.cancel();
      if (authUri != null) {
        _verificationHelpTimer = Timer(const Duration(seconds: 20), () {
          if (mounted) {
            unawaited(showExtensionVerificationHelpDialog(context, authUri!,
                bridge: bridge, extensionId: result.owner ?? extensionId));
          }
        });
      }
    } else if (authUri != null) {
      // Browser couldn't be launched — surface the link so the user isn't stuck.
      unawaited(showExtensionVerificationHelpDialog(context, authUri!,
          bridge: bridge, extensionId: extensionId, immediateFailure: true));
    }
    return result;
  }

  void _onSessionGrantCompleted(ExtensionSessionGrantEvent event) {
    _receivedGrant = true;
    _verificationHelpTimer?.cancel();
    _verification.onGrantCompleted(
      event.extensionId,
      event.success,
      ref.read(downloadQueueProvider),
    );
    if (!mounted) return;
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        event.success
            ? t.extensionVerificationSucceeded
            : t.extensionVerificationFailed,
      ),
    ));
  }

  Future<void> _handleSharedUrl(String shared) async {
    _handledSharedUrl = true;
    ref.read(whatsNewSheetRouteProvider).removeIfActive();
    final url = firstWebLink(shared) ?? shared;
    widget.shell.goBranch(0, initialLocation: widget.shell.currentIndex == 0);
    if (!context.mounted) return;
    if (isImportInput(url)) {
      unawaited(context.push('/search/import', extra: url));
      return;
    }
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(t.loadingSharedLink)));
    await ref.read(searchProvider.notifier).resolveFromUrl(url);
    if (!mounted) return;
    final results = ref.read(searchProvider).value;
    if (results != null && results.tracks.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(t.shareUrlNotRecognized)));
    }
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    _grantSub?.cancel();
    _verificationHelpTimer?.cancel();
    _verification.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      // Each tab branch has its own Navigator nested inside the root one. Once
      // you switch tabs, the root router stops seeing pages pushed inside a
      // branch, so system-back skipped straight past them and closed the app
      // (repro: open a Settings sub-page, switch tabs, switch back, press back).
      // Route back into the active branch, and only leave the app when that
      // branch genuinely has nothing left to pop.
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final branch = widget.shell.shellRouteContext.navigatorKey.currentState;
          if (branch != null && branch.canPop()) {
            branch.pop();
            return;
          }
          SystemNavigator.pop();
        },
        child: widget.shell,
      ),
      // Pages run behind the floating bar; the scaffold hands them its height as
      // bottom padding, which each scroll view must keep clear.
      extendBody: true,
      bottomNavigationBar: FloatingBars(
        children: [
          // The Queue page already leads with the running download.
          if (widget.shell.currentIndex != 2)
            _DownloadBar(onTap: () => widget.shell.goBranch(2)),
          FloatingNavBar(
            selectedIndex: widget.shell.currentIndex,
            onSelected: (i) =>
                widget.shell.goBranch(i, initialLocation: i == widget.shell.currentIndex),
            items: [
              (icon: Icons.search, label: t.tabSearch),
              (icon: Icons.library_music_outlined, label: t.tabLibrary),
              (icon: Icons.download_outlined, label: t.tabQueue),
              (icon: Icons.wifi_tethering, label: t.tabServer),
              (icon: Icons.settings_outlined, label: t.tabSettings),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Persistent download activity bar — shows above nav when a download is active
// ---------------------------------------------------------------------------

class _DownloadBar extends ConsumerWidget {
  const _DownloadBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(downloadQueueProvider);
    final active = entries.where((e) =>
        e.status == 'downloading' || e.status == 'finalizing').toList();
    final queued = entries.where((e) => e.status == 'queued').length;

    if (active.isEmpty && queued == 0) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final current = active.isNotEmpty ? active.first : entries.first;
    final progress = current.progress.clamp(0.0, 1.0);
    final isDownloading = current.status == 'downloading';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Material(
        color: tokens.surface2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: tokens.lineSoft),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: Row(
              children: [
                CoverArt(
                  url: current.track.coverUrl,
                  size: 40,
                  radius: 12,
                  fallbackIcon: Icons.music_note,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.track.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      WaveProgress(
                        height: 12,
                        value: isDownloading && progress == 0 ? null : progress,
                      ),
                    ],
                  ),
                ),
                if (queued > 0) ...[
                  const SizedBox(width: AppSpace.md),
                  Text(
                    '+$queued',
                    style: tokens.mono
                        .merge(AppText.caption)
                        .copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
                const SizedBox(width: AppSpace.xs),
                Icon(Icons.chevron_right, size: 18, color: tokens.muted2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
