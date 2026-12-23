/// A downloadable audio quality the source declares in its manifest
/// (`quality_options`). The [id] is the token the backend matches against
/// when honouring a user's quality choice (see extension_providers.go).
class ExtensionQualityOption {
  final String id, label, description;

  const ExtensionQualityOption({
    required this.id,
    required this.label,
    this.description = '',
  });

  factory ExtensionQualityOption.fromJson(Map<String, dynamic> j) {
    final id = (j['id'] ?? '').toString();
    final label = (j['label'] ?? '').toString();
    return ExtensionQualityOption(
      id: id,
      label: label.isNotEmpty ? label : id,
      description: (j['description'] ?? '').toString(),
    );
  }
}

/// A setting declared by an extension manifest. Defaults are display-only.
class ExtensionSetting {
  final String key, label, type;
  final Object? defaultValue;
  final String? description;
  final List<String> options;
  final String? action;
  final bool secret, required, grantsNetwork;

  const ExtensionSetting({
    required this.key,
    required this.label,
    this.type = 'string',
    this.defaultValue,
    this.description,
    this.options = const [],
    this.action,
    this.secret = false,
    this.required = false,
    this.grantsNetwork = false,
  });

  factory ExtensionSetting.fromJson(Map<String, dynamic> json) =>
      ExtensionSetting(
        key: (json['key'] ?? '').toString(),
        label: (json['label'] ?? '').toString(),
        type: (json['type'] ?? 'string').toString(),
        defaultValue: json['default'],
        description: json['description']?.toString(),
        options:
            (json['options'] as List?)?.map((e) => e.toString()).toList() ??
            const [],
        action: json['action']?.toString(),
        secret: json['secret'] == true,
        required: json['required'] == true,
        grantsNetwork: json['grantsNetwork'] == true,
      );
}

/// Id of our Archive.org extension.
const kArchiveExtensionId = 'archive-org';

class InstalledExtension {
  final String id, name, version, displayName, description, status;
  final String? iconPath;
  final bool enabled,
      hasMetadataProvider,
      hasDownloadProvider,
      hasLyricsProvider;
  final List<String> types, permissions;
  final Map<String, dynamic> capabilities;
  final List<ExtensionQualityOption> qualityOptions;
  final List<ExtensionSetting> settings;

  const InstalledExtension({
    required this.id,
    required this.name,
    required this.version,
    required this.enabled,
    required this.types,
    required this.displayName,
    required this.description,
    required this.status,
    this.iconPath,
    required this.permissions,
    required this.hasMetadataProvider,
    required this.hasDownloadProvider,
    required this.hasLyricsProvider,
    this.capabilities = const {},
    this.qualityOptions = const [],
    this.settings = const [],
  });

  bool get hasHomeFeed => capabilities['homeFeed'] == true;

  /// Mirrors upstream's downloadTransfer policy and its default of 3.
  int get maxConcurrentDownloads {
    final transfer = capabilities['downloadTransfer'];
    final limit = transfer is Map ? transfer['maxConcurrentDownloads'] : null;
    return limit is num ? limit.round().clamp(1, 3) : 3;
  }

  /// The source hands lossless audio back inside a container the app has to
  /// unwrap (Amazon's FLAC tier ships FLAC inside MP4). Both spellings are
  /// accepted because extensions in the wild use either.
  bool get requiresContainerConversion =>
      capabilities['requiresContainerConversion'] == true ||
      capabilities['requiresNativeContainerConversion'] == true;

  factory InstalledExtension.fromJson(
    Map<String, dynamic> j,
  ) => InstalledExtension(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    version: (j['version'] ?? '').toString(),
    enabled: j['enabled'] == true,
    types: (j['types'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    displayName: (j['display_name'] ?? j['name'] ?? '').toString(),
    description: (j['description'] ?? '').toString(),
    status: (j['status'] ?? '').toString(),
    iconPath: j['icon_path']?.toString(),
    permissions:
        (j['permissions'] as List?)?.map((e) => e.toString()).toList() ??
        const [],
    hasMetadataProvider: j['has_metadata_provider'] == true,
    hasDownloadProvider: j['has_download_provider'] == true,
    hasLyricsProvider: j['has_lyrics_provider'] == true,
    capabilities:
        (j['capabilities'] as Map?)?.cast<String, dynamic>() ?? const {},
    settings:
        (j['settings'] as List?)
            ?.whereType<Map>()
            .map((s) => ExtensionSetting.fromJson(s.cast<String, dynamic>()))
            .toList() ??
        const [],
    qualityOptions:
        (j['quality_options'] as List?)
            ?.whereType<Map>()
            .map(
              (q) => ExtensionQualityOption.fromJson(q.cast<String, dynamic>()),
            )
            .toList() ??
        const [],
  );
}
