import 'package:flutter/material.dart';
import '../models/installed_extension.dart';
import '../models/track.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';
import 'cover_lead.dart';
import 'cover_page.dart';

/// The result of a user's selection in the download sheet.
class DownloadChoice {
  const DownloadChoice({this.sourceId, this.quality});

  final String? sourceId;
  final String? quality;
}

Future<void> showDownloadAdmission(
  BuildContext context,
  Future<bool> admission, {
  bool showStarted = true,
}) async {
  final t = AppLocalizations.of(context);
  String? message;
  var duration = const Duration(seconds: 4);
  try {
    if (!await admission) {
      message = t.alreadyInDownloadQueue;
      duration = const Duration(seconds: 2);
    } else if (showStarted) {
      message = t.downloadStarted;
    }
  } catch (_) {
    message = t.downloadFailed;
  }
  if (context.mounted && message != null) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), duration: duration));
  }
}

void showBatchDownloadResult(
  BuildContext context,
  ({int added, int downloaded, int queued}) result,
) {
  final t = AppLocalizations.of(context);
  final messages = [
    if (result.added > 0) t.batchAddedToQueue(result.added),
    if (result.downloaded > 0) t.batchSkippedDownloaded(result.downloaded),
    if (result.queued > 0) t.batchSkippedQueued(result.queued),
  ];
  if (messages.isNotEmpty) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(messages.join(' · '))));
  }
}

// ---------------------------------------------------------------------------
// Quality options (label, tech description, short key)
// ---------------------------------------------------------------------------
const _kQualityOptions = [
  _QualityOption(label: 'FLAC · Hi-Res', desc: 'FLAC 24-bit / 96.0 kHz', value: 'hires'),
  _QualityOption(label: 'FLAC · CD', desc: 'FLAC 16-bit / 44.1 kHz', value: 'cd'),
  _QualityOption(label: 'MP3', desc: '320 kbps', value: 'mp3'),
];

class _QualityOption {
  const _QualityOption({
    required this.label,
    required this.desc,
    required this.value,
  });

  final String label;
  final String desc;
  final String value;
}

/// The sources that can deliver [tracks]. Archive.org holds its own recordings
/// only: it is the one choice for them and no choice for anything else.
List<InstalledExtension> downloadSourcesFor(
  Iterable<Track> tracks,
  List<InstalledExtension> sources,
) {
  final own = tracks.every((e) => e.source == kArchiveExtensionId);
  return sources.where((e) => (e.id == kArchiveExtensionId) == own).toList();
}

/// Shows the bottom-sheet and returns a [DownloadChoice] or null (cancelled).
/// [batch] is every song the choice applies to, when there is more than [track].
Future<DownloadChoice?> showDownloadSheet(
  BuildContext context, {
  required Track track,
  required List<InstalledExtension> sources,
  List<Track>? batch,
}) {
  final usable = downloadSourcesFor(batch ?? [track], sources);
  return showModalBottomSheet<DownloadChoice>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    // Short viewports (old/low-res phones, DAPs, landscape) must not push the
    // sheet under the status bar.
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    builder: (_) =>
        DownloadSheet(track: track, batch: batch, sources: usable),
  );
}

// ---------------------------------------------------------------------------
// Sheet widget — StatefulWidget for local selection state
// ---------------------------------------------------------------------------
class DownloadSheet extends StatefulWidget {
  const DownloadSheet({
    super.key,
    required this.track,
    this.batch,
    required this.sources,
  });

  final Track track;
  final List<Track>? batch;
  final List<InstalledExtension> sources;

  @override
  State<DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<DownloadSheet> {
  late String? _selectedSourceId;
  late String _selectedQuality;

  @override
  void initState() {
    super.initState();
    _selectedSourceId =
        widget.sources.isNotEmpty ? widget.sources.first.id : null;
    _selectedQuality = _qualityOptionsFor(_selectedSourceId).first.value;
  }

  InstalledExtension? _sourceById(String? id) {
    for (final s in widget.sources) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Quality options for [sourceId]: the source's own declared options
  /// (whose `value` is the extension quality id the backend matches on), or
  /// the built-in fallback list when the source declares none.
  List<_QualityOption> _qualityOptionsFor(String? sourceId) {
    final src = _sourceById(sourceId);
    if (src != null && src.qualityOptions.isNotEmpty) {
      return src.qualityOptions
          .map((q) => _QualityOption(
                label: q.label,
                desc: q.description,
                value: q.id,
              ))
          .toList();
    }
    return _kQualityOptions;
  }

  /// Our own extension's qualities, in the app's language.
  String _qualityLabel(AppLocalizations t, _QualityOption option) {
    if (_selectedSourceId != kArchiveExtensionId) return option.label;
    return switch (option.value) {
      'HIGH' => t.archiveQualityHigh,
      'LIGHT' => t.archiveQualityLight,
      _ => option.label,
    };
  }

  void _selectSource(String id) {
    setState(() {
      _selectedSourceId = id;
      final opts = _qualityOptionsFor(id);
      if (!opts.any((o) => o.value == _selectedQuality)) {
        _selectedQuality = opts.first.value;
      }
    });
  }

  /// The album's name when every song in the batch shares it.
  String get _title {
    final batch = widget.batch;
    final album = widget.track.albumName;
    return batch != null &&
            batch.length > 1 &&
            album != null &&
            album.isNotEmpty &&
            batch.every((track) => track.albumName == album)
        ? album
        : widget.track.name;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final songs = widget.batch?.length ?? 1;

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Everything above the button scrolls, so the sheet still works when
          // the viewport is shorter than its content.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(cs, songs > 1 ? t.albumTrackCount(songs) : null),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(t.downloadSheetSource),
                        if (widget.sources.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: tokens.warnSoft,
                              border: Border.all(color: tokens.warnLine),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              t.downloadSheetNoSources,
                              style: AppText.body.copyWith(color: tokens.warn),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final source in widget.sources)
                                _SourceChip(
                                  source: source,
                                  isSelected: _selectedSourceId == source.id,
                                  onTap: () => _selectSource(source.id),
                                ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        _label(t.downloadSheetQuality),
                        _qualities(t, cs, tokens),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Pinned below the scroll area so it is always reachable.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                // No download source -> nothing to download from; disable.
                onPressed: widget.sources.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(
                        DownloadChoice(
                          sourceId: _selectedSourceId,
                          quality: _selectedQuality,
                        ),
                      ),
                icon: const Icon(Icons.download_outlined),
                label: Text(t.downloadCta),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(ColorScheme cs, String? count) {
    final size = MediaQuery.sizeOf(context);
    final byWidth = size.width * 0.30;
    final byHeight = size.height * 0.14;
    return Stack(
      children: [
        CoverLead(
          url: widget.track.coverUrl,
          fallbackIcon: Icons.music_note,
          ground: cs.surfaceContainer,
          topShade: 0.3,
          solidBottom: 0,
          artSpace: byWidth < byHeight ? byWidth : byHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BigText(_title, style: AppText.pageTitle),
                const SizedBox(height: 2),
                Text(
                  [widget.track.artists, ?count].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: cs.onSurface),
                ),
              ],
            ),
          ),
        ),
        // Grab handle
        Positioned(
          top: 10,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Text(
      text,
      style: AppText.body.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );

  Widget _qualities(AppLocalizations t, ColorScheme cs, AppTokens tokens) =>
      RadioGroup<String>(
        groupValue: _selectedQuality,
        onChanged: (v) {
          if (v != null) setState(() => _selectedQuality = v);
        },
        child: Column(
          children: [
            for (final option in _qualityOptionsFor(_selectedSourceId))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  type: MaterialType.transparency,
                  child: RadioListTile<String>(
                    value: option.value,
                    selected: option.value == _selectedQuality,
                    tileColor: tokens.surface2,
                    selectedTileColor: tokens.accentSoft,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        width: 1.5,
                        color: option.value == _selectedQuality
                            ? cs.primary
                            : Colors.transparent,
                      ),
                    ),
                    title: Text(
                      _qualityLabel(t, option),
                      style: AppText.title.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    subtitle: option.desc.isEmpty
                        ? null
                        : Text(
                            option.desc,
                            style: tokens.mono
                                .merge(AppText.caption)
                                .copyWith(color: cs.onSurfaceVariant),
                          ),
                  ),
                ),
              ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
// Source chip
// ---------------------------------------------------------------------------
class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.source,
    required this.isSelected,
    required this.onTap,
  });

  final InstalledExtension source;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    return ChoiceChip(
      label: Text(source.displayName),
      labelStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        color: isSelected ? cs.primary : cs.onSurface,
      ),
      color: WidgetStatePropertyAll(
        isSelected ? tokens.accentSoft : tokens.surface2,
      ),
      side: BorderSide(
        width: 1.5,
        color: isSelected ? cs.primary : Colors.transparent,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      selected: isSelected,
      onSelected: (_) => onTap(),
    );
  }
}
