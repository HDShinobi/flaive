import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/utils/extension_auth_launcher.dart';

class _PendingBridge extends BackendBridge {
  _PendingBridge(this.pending);
  final Map<String, dynamic> pending;

  @override
  Future<Map<String, dynamic>?> getExtensionPendingAuth(String id) async =>
      pending;

  final _events = StreamController<ExtensionSessionGrantEvent>.broadcast();
  final completed = <(String, String)>[];

  void grant(String id) => _events
      .add(ExtensionSessionGrantEvent(extensionId: id, success: true));

  @override
  Stream<ExtensionSessionGrantEvent> get extensionSessionGrantEvents =>
      _events.stream;

  @override
  Future<bool> completeSessionGrant(
      {required String state, required String grant}) async {
    completed.add((state, grant));
    this.grant('amazon');
    return true;
  }
}

void main() {
  group('isExtensionVerificationRequired', () {
    test('matches the textual VERIFY_REQUIRED family', () {
      expect(isExtensionVerificationRequired('VERIFY_REQUIRED'), isTrue);
      expect(isExtensionVerificationRequired('needs verification'), isTrue);
      expect(
        isExtensionVerificationRequired('signed session is not authenticated'),
        isTrue,
      );
      expect(isExtensionVerificationRequired('Unauthorized'), isTrue);
      expect(isExtensionVerificationRequired('precondition required'), isTrue);
    });

    test('matches numeric HTTP 401 / 428 statuses in various shapes', () {
      expect(isExtensionVerificationRequired('download failed: HTTP 401'),
          isTrue);
      expect(isExtensionVerificationRequired('session exchange failed: HTTP 428'),
          isTrue);
      expect(isExtensionVerificationRequired('status 401'), isTrue);
      expect(isExtensionVerificationRequired('428: precondition'), isTrue);
      expect(isExtensionVerificationRequired('got 401 for /session'), isTrue);
    });

    test('does not match unrelated errors or unrelated numbers', () {
      expect(isExtensionVerificationRequired('network error'), isFalse);
      expect(isExtensionVerificationRequired('HTTP 404 not found'), isFalse);
      expect(isExtensionVerificationRequired('downloaded 401 bytes'), isFalse);
      expect(isExtensionVerificationRequired('HTTP 500'), isFalse);
      expect(isExtensionVerificationRequired('Track 1401: gone'), isFalse);
      expect(isExtensionVerificationRequired('id 55428 for album'), isFalse);
    });
  });

  group('failureNeedsVerification', () {
    test('trusts the type over the words', () {
      expect(
        failureNeedsVerification(
            errorType: 'verification_required', error: 'sign in'),
        isTrue,
      );
      for (final type in [
        'rate_limited',
        'server_busy',
        'clock_skew',
        'transfer_pending',
        'authentication_error',
        'provider_auth_failed',
        'request_auth_invalid',
        'provider_reauth_required',
      ]) {
        expect(
          failureNeedsVerification(
              errorType: type, error: 'Verification required: HTTP 401'),
          isFalse,
          reason: type,
        );
      }
    });

    test('reads the words when the type says nothing about it', () {
      expect(failureNeedsVerification(error: 'VERIFY_REQUIRED'), isTrue);
      expect(
        failureNeedsVerification(errorType: 'unknown', error: 'HTTP 401'),
        isTrue,
      );
      expect(failureNeedsVerification(error: null), isFalse);
    });
  });

  group('openPendingExtensionVerification', () {
    test('takes nothing but a secure web page from an extension', () async {
      for (final address in [
        'file:///data/x.html',
        'intent://x#Intent;end',
        'http://example.com/verify',
        'https://user:pw@example.com/verify',
        'https:///verify',
      ]) {
        final shown = <Uri>[];
        final result = await openPendingExtensionVerification(
          _PendingBridge({'auth_url': address}),
          'amazon',
          onAuthUri: shown.add,
        );
        expect(result.opened, isFalse, reason: address);
        expect(shown, isEmpty, reason: address);
      }
    });

    test('says when no browser is needed any more', () async {
      final result = await openPendingExtensionVerification(
        _PendingBridge({'authenticated': true}),
        'amazon',
      );
      expect(result.opened, isFalse);
      expect(result.alreadyVerified, isTrue);
    });
  });

  group('showExtensionVerificationHelpDialog', () {
    final authUri =
        Uri.parse('https://api.zarz.moe/v2/challenge?id=abc123&cb=spotiflac');

    Future<_PendingBridge> open(WidgetTester tester) async {
      final bridge = _PendingBridge(const {});
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showExtensionVerificationHelpDialog(
                    context,
                    authUri,
                    bridge: bridge,
                    extensionId: 'amazon',
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return bridge;
    }

    void clipboardHolds(WidgetTester tester, String text) =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async =>
              call.method == 'Clipboard.getData' ? {'text': text} : null,
        );

    testWidgets('shows the verification URL and its actions', (tester) async {
      await open(tester);
      expect(find.text(authUri.toString()), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsOneWidget);
      expect(find.byIcon(Icons.content_paste), findsOneWidget);
      expect(find.byIcon(Icons.open_in_browser), findsOneWidget);
    });

    testWidgets('finishes from the return link pasted by hand', (tester) async {
      final bridge = await open(tester);
      clipboardHolds(tester, 'mornye://session-grant?state=s1&grant=gr_1');
      await tester.tap(find.byIcon(Icons.content_paste));
      await tester.pumpAndSettle();
      expect(bridge.completed, [('s1', 'gr_1')]);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('says so when the clipboard holds something else',
        (tester) async {
      final bridge = await open(tester);
      clipboardHolds(tester, 'https://example.com');
      await tester.tap(find.byIcon(Icons.content_paste));
      await tester.pumpAndSettle();
      expect(bridge.completed, isEmpty);
      expect(find.textContaining('No return link'), findsOneWidget);
    });

    testWidgets('closes by itself only for its own source', (tester) async {
      final bridge = await open(tester);
      bridge.grant('tidal-web');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      bridge.grant('amazon');
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  test('parseSessionGrantLink reads only return links', () {
    expect(
      parseSessionGrantLink(
          ' mornye://session-grant?cb_version=v2grant&state=a-_b&grant=gr_x\n'),
      (state: 'a-_b', grant: 'gr_x'),
    );
    expect(parseSessionGrantLink('spotiflac://session-grant?state=a&code=c'),
        (state: 'a', grant: 'c'));
    for (final text in [
      '',
      'mornye://session-grant?state=a',
      'mornye://search?state=a&grant=b',
      'https://session-grant?state=a&grant=b',
    ]) {
      expect(parseSessionGrantLink(text), isNull, reason: text);
    }
  });
}
