import 'package:flutter/material.dart';
import '../models/installed_extension.dart';
import '../models/track.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';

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
    context: context,
    isScrollControlled: true,
    // Short viewports (old/low-res phones, DAPs, landscape) must not push the
    // sheet under the status bar.
    useSafeArea: true,
    builder: (_) => _DownloadSheet(track: track, sources: usable),
  );
}

// ---------------------------------------------------------------------------
// Sheet widget — StatefulWidget for local selection state
// ---------------------------------------------------------------------------
class _DownloadSheet extends StatefulWidget {
  const _DownloadSheet({required this.track, required this.sources});

  final Track track;
  final List<InstalledExtension> sources;

  @override
  State<_DownloadSheet> createState() => _DownloadSheetState();
}

class _DownloadSheetState extends State<_DownloadSheet> {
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

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final tokens = context.tokens;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Grab handle
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Everything between the handle and the CTA scrolls, so the sheet
            // still works when the viewport is shorter than its content.
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Track header
                    Row(
                      children: [
                        // Small cover / initial-letter fallback (42px)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: widget.track.coverUrl != null
                                ? Image.network(
                                    widget.track.coverUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (context, error, stackTrace) =>
                                            _coverFallback(
                                                widget.track.name, tokens, cs),
                                  )
                                : _coverFallback(
                                    widget.track.name, tokens, cs),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.track.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodyMedium
                                    ?.copyWith(color: cs.onSurface),
                              ),
                              Text(
                                widget.track.artists,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodySmall
                                    ?.copyWith(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // "Nguon" section
                    Text(
                      t.downloadSheetSource,
                      style:
                          tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    if (widget.sources.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tokens.warnSoft,
                          border: Border.all(color: tokens.warnLine),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t.downloadSheetNoSources,
                          style: tt.bodySmall?.copyWith(color: tokens.warn),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: widget.sources.map((src) {
                          final isSelected = _selectedSourceId == src.id;
                          return _SourceChip(
                            source: src,
                            isSelected: isSelected,
                            onTap: () => _selectSource(src.id),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 20),

                    // "Chat luong" section
                    Text(
                      t.downloadSheetQuality,
                      style:
                          tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    RadioGroup<String>(
                      groupValue: _selectedQuality,
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedQuality = v);
                      },
                      child: Column(
                        children:
                            _qualityOptionsFor(_selectedSourceId).map((opt) {
                          return RadioListTile<String>(
                            value: opt.value,
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(
                              _qualityLabel(t, opt),
                              style:
                                  tt.bodyMedium?.copyWith(color: cs.onSurface),
                            ),
                            subtitle: opt.desc.isEmpty
                                ? null
                                : Text(
                                    opt.desc,
                                    style: tokens.mono.copyWith(
                                      fontSize: 11,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // CTA — pinned below the scroll area so it is always reachable.
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                // No download source -> nothing to download from; disable.
                onPressed: widget.sources.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(
                          DownloadChoice(
                            sourceId: _selectedSourceId,
                            quality: _selectedQuality,
                          ),
                        ),
                child: Text(t.downloadCta),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _coverFallback(String name, AppTokens tokens, ColorScheme cs) {
  final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
  return Container(
    color: tokens.surface3,
    child: Center(
      child: Text(
        initial,
        style: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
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

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? tokens.accentSoft : tokens.surface2,
          border: Border.all(
            color: isSelected ? tokens.accentLine : cs.outline,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Health dot
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: cs.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              source.displayName,
              style: TextStyle(
                color: isSelected ? cs.primary : cs.onSurface,
                fontSize: 13,
                fontWeight:
                    isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
