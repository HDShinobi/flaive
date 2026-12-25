import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../services/backend_bridge.dart';

/// Detects the "needs browser verification" family of errors extensions
/// raise when a signed-session challenge hasn't been completed yet (see
/// rust_backend/crates/extensions/src/signed_session/exchange.rs).
bool isExtensionVerificationRequired(Object error) {
  final message = error.toString().toLowerCase();
  return message.contains('verify_required') ||
      message.contains('verification_required') ||
      message.contains('verification required') ||
      message.contains('needsverification') ||
      message.contains('needs verification') ||
      message.contains('session is not authenticated') ||
      message.contains('unauthorized') ||
      message.contains('precondition required') ||
      _containsHttpStatusCode(message, '401') ||
      _containsHttpStatusCode(message, '428');
}

/// Failures the engine names itself. Their text may still mention a session or
/// a status code, but a browser cannot fix any of them.
const _notVerificationTypes = {
  'clock_skew',
  'server_busy',
  'rate_limited',
  'transfer_pending',
  'authentication_error',
  'provider_auth_failed',
  'request_auth_invalid',
  'provider_reauth_required',
};

/// Whether a failed download waits for the browser. The engine's [errorType]
/// decides when it says something about it, the words of [error] otherwise.
bool failureNeedsVerification({String? errorType, String? error}) {
  final type = errorType?.trim().toLowerCase();
  if (type == 'verification_required') return true;
  if (_notVerificationTypes.contains(type)) return false;
  return isExtensionVerificationRequired(error ?? '');
}

/// Matches an HTTP status [code] embedded in a lowercased error [message]
/// without misfiring on unrelated numbers (e.g. "downloaded 401 bytes").
/// Mirrors upstream SpotiFLAC's detection so a session that failed server-side
/// with a bare `HTTP 401`/`428` still opens the verification challenge.
bool _containsHttpStatusCode(String message, String code) {
  return message.contains('http $code') ||
      message.contains('http status $code') ||
      message.contains('status $code') ||
      // A track id may end in the same digits.
      RegExp('\\b$code(?: for |:|;)').hasMatch(message);
}

/// What came of asking for a source's verification page.
class VerificationOpening {
  const VerificationOpening({
    this.opened = false,
    this.alreadyVerified = false,
    this.owner,
  });

  /// A browser was launched.
  final bool opened;

  /// The source no longer needs one; the download can simply run again.
  final bool alreadyVerified;

  /// The source whose grant to wait for, when several share one page.
  final String? owner;
}

/// The address comes from an extension. Anything but a web page could open a
/// local file or another app.
bool _isSecureWebPage(Uri uri) =>
    uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty;

/// Opens the pending browser-auth challenge for [extensionId], if any.
///
/// [onAuthUri] is invoked with the resolved challenge URL before launching, so
/// the caller can surface a manual fallback (copy-link help dialog) when the
/// browser can't be opened — the URL is only known here.
Future<VerificationOpening> openPendingExtensionVerification(
  BackendBridge bridge,
  String extensionId, {
  void Function(Uri authUri)? onAuthUri,
}) async {
  final normalizedId = extensionId.trim();
  if (normalizedId.isEmpty) return const VerificationOpening();

  try {
    final pending = await bridge.getExtensionPendingAuth(normalizedId);
    if (pending?['authenticated'] == true) {
      return const VerificationOpening(alreadyVerified: true);
    }
    final authUrl = pending?['auth_url']?.toString().trim() ?? '';
    final uri = Uri.tryParse(authUrl);
    if (uri == null || !_isSecureWebPage(uri)) {
      return const VerificationOpening();
    }
    onAuthUri?.call(uri);

    final owner = pending?['verification_owner']?.toString().trim() ?? '';
    return VerificationOpening(
      opened: await _launchVerificationUrl(uri),
      owner: owner.isEmpty ? null : owner,
    );
  } catch (_) {
    return const VerificationOpening();
  }
}

/// Tries the in-app browser first, then an external app. Returns whether a
/// browser was launched.
Future<bool> _launchVerificationUrl(Uri uri) async {
  var launched = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
  if (!launched) {
    launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  return launched;
}

/// Reads the link the verification page offers to copy when the browser does
/// not return to the app. Null when [text] is something else.
({String state, String grant})? parseSessionGrantLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null ||
      !const {'mornye', 'spotiflac'}.contains(uri.scheme) ||
      uri.host != 'session-grant') {
    return null;
  }
  final query = uri.queryParameters;
  final grant = (query['grant'] ?? query['code'])?.trim() ?? '';
  final state = query['state']?.trim() ?? '';
  return grant.isEmpty || state.isEmpty ? null : (state: state, grant: grant);
}

/// Shows a dialog with the verification [authUri] so the user can complete the
/// signed-session challenge manually: copying the link, retrying the browser,
/// or pasting the return link when the browser stayed on its page. Used as a
/// fallback when the automatic launch fails ([immediateFailure]) and as a nudge
/// when verification is taking a while. Closes itself once [extensionId] is
/// verified.
Future<void> showExtensionVerificationHelpDialog(
  BuildContext context,
  Uri authUri, {
  required BackendBridge bridge,
  required String extensionId,
  bool immediateFailure = false,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _VerificationHelpDialog(
        authUri: authUri,
        bridge: bridge,
        extensionId: extensionId,
        immediateFailure: immediateFailure,
      ),
    );

class _VerificationHelpDialog extends StatefulWidget {
  const _VerificationHelpDialog({
    required this.authUri,
    required this.bridge,
    required this.extensionId,
    required this.immediateFailure,
  });

  final Uri authUri;
  final BackendBridge bridge;
  final String extensionId;
  final bool immediateFailure;

  @override
  State<_VerificationHelpDialog> createState() =>
      _VerificationHelpDialogState();
}

class _VerificationHelpDialogState extends State<_VerificationHelpDialog> {
  late final StreamSubscription<ExtensionSessionGrantEvent> _grants;
  bool _pasting = false;
  // Shown in the dialog: a snack bar would sit behind its barrier.
  String? _notice;
  bool _noticeIsError = false;

  @override
  void initState() {
    super.initState();
    _grants = widget.bridge.extensionSessionGrantEvents.listen((event) {
      if (!event.success || event.extensionId != widget.extensionId) return;
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_grants.cancel());
    super.dispose();
  }

  void _say(String notice, {bool isError = false}) => setState(() {
        _notice = notice;
        _noticeIsError = isError;
      });

  Future<void> _paste() async {
    final t = AppLocalizations.of(context);
    setState(() {
      _pasting = true;
      _notice = null;
    });
    var done = false;
    var error = t.extensionVerificationFailed;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final link = parseSessionGrantLink(data?.text ?? '');
      if (link == null) {
        error = t.extensionVerificationNoReturnLink;
      } else {
        done = await widget.bridge
            .completeSessionGrant(state: link.state, grant: link.grant);
      }
    } on PlatformException {
      // Reported below, like any other refusal.
    }
    if (!mounted) return;
    setState(() => _pasting = false);
    if (!done) _say(error, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final notice = _notice;
    return AlertDialog(
      title: Text(widget.immediateFailure
          ? t.extensionVerificationHelpTitleManual
          : t.extensionVerificationHelpTitleWaiting),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notice != null) ...[
            Text(
              notice,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _noticeIsError
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(widget.immediateFailure
              ? t.extensionVerificationHelpMessageManual
              : t.extensionVerificationHelpMessageWaiting),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                widget.authUri.toString(),
                maxLines: 4,
                minLines: 1,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.extensionVerificationClose),
        ),
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: Text(t.extensionVerificationCopyLink),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: widget.authUri.toString()));
            _say(t.extensionVerificationLinkCopied);
          },
        ),
        TextButton.icon(
          icon: const Icon(Icons.content_paste),
          label: Text(t.extensionVerificationPasteLink),
          onPressed: _pasting ? null : _paste,
        ),
        FilledButton.icon(
          icon: const Icon(Icons.open_in_browser),
          label: Text(t.extensionVerificationOpenBrowser),
          // Stays open: the return link may still have to be pasted here.
          onPressed: () => unawaited(_launchVerificationUrl(widget.authUri)),
        ),
      ],
    );
  }
}
