import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/update_checker.dart';

enum WhatsNewPicture { importLink, downloadTags, coverLed, cancelled }

typedef WhatsNewText = String Function(AppLocalizations t);

class WhatsNewCard {
  const WhatsNewCard({
    required this.icon,
    required this.title,
    required this.body,
    this.picture,
  });

  final IconData icon;
  final WhatsNewText title, body;
  final WhatsNewPicture? picture;
}

class WhatsNewEntry {
  const WhatsNewEntry({
    required this.version,
    required this.cards,
    this.extraLine,
  });

  final String version;
  final List<WhatsNewCard> cards;
  final WhatsNewText? extraLine;
}

/// Oldest first.
final List<WhatsNewEntry> whatsNewEntries = [
  WhatsNewEntry(
    version: '0.16.0',
    cards: [
      WhatsNewCard(
        icon: Icons.link,
        title: (t) => t.whatsNewImportTitle,
        body: (t) => t.whatsNewImportBody,
        picture: WhatsNewPicture.importLink,
      ),
      WhatsNewCard(
        icon: Icons.sell_outlined,
        title: (t) => t.whatsNewTagsTitle,
        body: (t) => t.whatsNewTagsBody,
        picture: WhatsNewPicture.downloadTags,
      ),
    ],
    extraLine: (t) => t.whatsNewFixes,
  ),
  WhatsNewEntry(
    version: '1.0.0',
    cards: [
      WhatsNewCard(
        icon: Icons.auto_awesome_outlined,
        title: (t) => t.whatsNewLookTitle,
        body: (t) => t.whatsNewLookBody,
        picture: WhatsNewPicture.coverLed,
      ),
      WhatsNewCard(
        icon: Icons.close,
        title: (t) => t.whatsNewCancelTitle,
        body: (t) => t.whatsNewCancelBody,
        picture: WhatsNewPicture.cancelled,
      ),
      WhatsNewCard(
        icon: Icons.extension_outlined,
        title: (t) => t.whatsNewSourcesTitle,
        body: (t) => t.whatsNewSourcesBody,
      ),
    ],
    extraLine: (t) => t.whatsNewFixes,
  ),
  WhatsNewEntry(
    version: '1.0.1',
    cards: [
      WhatsNewCard(
        icon: Icons.folder_zip_outlined,
        title: (t) => t.whatsNewAlbumsTitle,
        body: (t) => t.whatsNewAlbumsBody,
      ),
    ],
    extraLine: (t) => t.whatsNewFixes,
  ),
];

const Set<String> whatsNewBugFixOnly = {'0.15.0'};

/// Newest entry at or below [version] in the same major.minor series.
/// Bug-fix-only releases may also show an earlier series.
WhatsNewEntry? whatsNewEntryFor(
  String version, {
  List<WhatsNewEntry>? entries,
  Set<String> bugFixOnly = whatsNewBugFixOnly,
}) {
  String series(String v) => v.split('.').take(2).join('.');
  for (final entry in (entries ?? whatsNewEntries).reversed) {
    if (isNewerVersion(entry.version, version)) continue;
    if (bugFixOnly.contains(version) ||
        series(entry.version) == series(version)) {
      return entry;
    }
  }
  return null;
}

WhatsNewEntry? whatsNewToShow({
  required String version,
  required bool onboardingSeen,
  required String? lastSeen,
  List<WhatsNewEntry>? entries,
  Set<String> bugFixOnly = whatsNewBugFixOnly,
}) {
  if (!onboardingSeen) return null;
  final entry = whatsNewEntryFor(
    version,
    entries: entries,
    bugFixOnly: bugFixOnly,
  );
  if (entry == null || lastSeen == null) return entry;
  return isNewerVersion(entry.version, lastSeen) ? entry : null;
}

/// Null when [version] may be released, otherwise what is missing.
String? whatsNewReleaseProblem(String version) {
  if (whatsNewBugFixOnly.contains(version)) return null;
  if (whatsNewEntries.any((e) => e.version == version && e.cards.isNotEmpty)) {
    return null;
  }
  return 'Add a WhatsNewEntry with cards for $version or list it in whatsNewBugFixOnly.';
}
