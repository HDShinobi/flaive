import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations_en.dart';
import 'package:lossless_music_download/l10n/app_localizations_vi.dart';
import 'package:lossless_music_download/models/whats_new.dart';
import 'package:lossless_music_download/services/update_checker.dart';

void main() {
  final card = WhatsNewCard(
    icon: Icons.link,
    title: (_) => 'Title',
    body: (_) => 'Body',
  );
  final entries = [
    for (final version in ['0.16.0', '0.17.0'])
      WhatsNewEntry(version: version, cards: [card]),
  ];
  const cases = [
    ('0.16.0', false, null, null),        // still in onboarding
    ('0.16.0', true, '0.16.0', null),     // new install, or opened again
    ('0.16.0', true, null, '0.16.0'),     // 0.15.0 upgrader, nothing stored
    ('0.16.1', true, '0.16.0', null),     // bug-fix release, already seen
    ('0.16.1', true, null, '0.16.0'),     // skipped 0.16.0
    ('0.17.0', true, null, '0.17.0'),     // newest only
    ('0.17.0', true, '0.16.0', '0.17.0'), // upgrade from a seen release
    ('0.18.0', true, null, null),         // new series without its own entry
    ('0.15.0', true, null, null),         // before the first entry
    ('0.16.0', true, 'garbage', '0.16.0'), // invalid stored version
    ('0.16.0', true, '0.17.0', null),     // downgrade
  ];
  for (final (version, onboarded, lastSeen, expected) in cases) {
    test(
      '$version onboarded=$onboarded lastSeen=$lastSeen shows $expected',
      () {
        final shown = whatsNewToShow(
          version: version,
          onboardingSeen: onboarded,
          lastSeen: lastSeen,
          entries: entries,
          bugFixOnly: {'0.15.0', '0.16.1'},
        );
        expect(shown?.version, expected);
      },
    );
  }

  test('only a listed bug-fix release can reuse an earlier series', () {
    expect(whatsNewEntryFor('0.18.0', entries: entries), isNull);
    expect(
      whatsNewEntryFor('0.18.0', entries: entries, bugFixOnly: {'0.18.0'}),
      same(entries.last),
    );
  });

  test('the pubspec version has an entry or is bug-fix only', () {
    final version = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1)!;
    expect(whatsNewReleaseProblem(version), isNull);
  });

  test('an unlisted version is a release problem', () {
    expect(whatsNewReleaseProblem('9.9.0'), contains('9.9.0'));
  });

  test('catalog is ordered and contains localized cards', () {
    expect(whatsNewEntries, isNotEmpty);
    String? previous;
    for (final entry in whatsNewEntries) {
      if (previous != null) {
        expect(isNewerVersion(entry.version, previous), isTrue);
      }
      previous = entry.version;
      expect(entry.cards.length, inInclusiveRange(1, 4));
      for (final t in [AppLocalizationsVi(), AppLocalizationsEn()]) {
        for (final card in entry.cards) {
          expect(card.title(t).trim(), isNotEmpty);
          expect(card.body(t).trim(), isNotEmpty);
        }
        final extra = entry.extraLine;
        if (extra != null) expect(extra(t).trim(), isNotEmpty);
      }
    }
  });

  test('0.16.0 introduces link import and download tags', () {
    expect(whatsNewReleaseProblem('0.16.0'), isNull);
    final entry = whatsNewEntryFor('0.16.0')!;
    expect(entry.cards.map((c) => c.icon), [Icons.link, Icons.sell_outlined]);
    expect(entry.cards.map((c) => c.picture), [
      WhatsNewPicture.importLink,
      WhatsNewPicture.downloadTags,
    ]);
    expect(entry.extraLine, isNotNull);
  });

  test('1.0.0 shows the new look first', () {
    final entry = whatsNewEntryFor('1.0.0')!;
    expect(entry.version, '1.0.0');
    expect(entry.cards.map((c) => c.picture), [
      WhatsNewPicture.coverLed,
      WhatsNewPicture.cancelled,
      null,
    ]);
  });
}
