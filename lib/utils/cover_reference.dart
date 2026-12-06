final _windowsAbsolutePath = RegExp(r'^[A-Za-z]:[\\/]');

String? normalizeCoverReference(Object? value) {
  if (value is! String) return null;
  final cover = value.trim();
  if (cover.startsWith('//')) return normalizeRemoteCover('https:$cover');
  return normalizeRemoteCover(cover) ??
      (cover.startsWith('/') ||
              cover.startsWith('content://') ||
              cover.startsWith('file://') ||
              _windowsAbsolutePath.hasMatch(cover)
          ? cover
          : null);
}

String? normalizeRemoteCover(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  final cover = trimmed.startsWith('//') ? 'https:$trimmed' : trimmed;
  final uri = Uri.tryParse(cover);
  return uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty
      ? cover
      : null;
}
