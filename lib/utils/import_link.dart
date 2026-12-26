import '../l10n/app_localizations.dart';

final _url = RegExp(r'''https?://[^\s"'<>]+''', caseSensitive: false);
final _code = RegExp(r'^\d{4}-\d{4}$');

/// Pages that only pass on to the address in one of their parameters.
const _wrappers = {
  'l.facebook.com': 'u',
  'lm.facebook.com': 'u',
  'l.instagram.com': 'u',
  'l.messenger.com': 'u',
  'www.google.com': 'q',
};

/// The first web address in [text], or null. An address copied from Facebook
/// or a Google result is replaced by the one it leads to.
String? firstWebLink(String text) {
  final link = _url.firstMatch(text)?.group(0);
  final uri = link == null ? null : Uri.tryParse(link);
  final parameter = _wrappers[uri?.host.toLowerCase()];
  if (parameter == null || parameter == 'q' && uri!.path != '/url') {
    return link;
  }
  try {
    final target = uri!.queryParameters[parameter];
    return target == null ? link : _url.matchAsPrefix(target)?.group(0) ?? link;
  } on FormatException {
    return link; // badly encoded
  }
}

/// Whether [text] should open the link import screen instead of a search:
/// a Google Drive, transfer.it or Downcode link, or a Downcode code written
/// with its dash. Eight bare digits stay a search.
bool isImportInput(String text) {
  final value = text.trim();
  if (_code.hasMatch(value)) return true;
  final host = Uri.tryParse(firstWebLink(value) ?? '')?.host.toLowerCase();
  return const {
    'drive.google.com',
    'docs.google.com',
    'drive.usercontent.google.com',
    'transfer.it',
    'www.transfer.it',
    'downcode.org',
    'www.downcode.org',
  }.contains(host);
}

/// Display name of the file host an imported song came from.
String importServiceName(String id) => switch (id) {
  'drive' => 'Google Drive',
  'transferit' => 'transfer.it',
  _ => id,
};

/// Explains an importer failure. [code] is the importer's own, with or without
/// the `import_` prefix it carries in the download queue. Null when unknown.
String? importErrorText(AppLocalizations t, String? code) =>
    switch (code?.replaceFirst('import_', '')) {
      'network' => t.importErrorNetwork,
      'not_found' => t.importErrorNotFound,
      'private' => t.importErrorPrivate,
      'quota' => t.importErrorQuota,
      'expired' => t.importErrorExpired,
      'password' => t.importErrorPassword,
      'locked' => t.importErrorLocked,
      'wrong_password' => t.importErrorWrongPassword,
      'unsupported' => t.importErrorUnsupported,
      'corrupt' => t.importErrorCorrupt,
      'empty' => t.importErrorEmpty,
      'storage' => t.importErrorStorage,
      'needs_archive' => t.importErrorNeedsArchive,
      _ => null,
    };
