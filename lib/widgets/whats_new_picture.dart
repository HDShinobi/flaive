import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/download_progress.dart';
import '../models/track.dart';
import '../models/whats_new.dart';
import '../theme/app_tokens.dart';
import '../util/queue_view.dart';
import 'cover_lead.dart';
import 'cover_page.dart';
import 'queue_item.dart';
import 'track_tile.dart';

const _cover = 'assets/whats_new/cover.jpg';

class WhatsNewPictureView extends StatelessWidget {
  const WhatsNewPictureView(this.picture, {super.key});

  final WhatsNewPicture picture;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final radius = BorderRadius.circular(AppRadius.md);
    return MediaQuery.withNoTextScaling(
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: IgnorePointer(
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: radius,
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: switch (picture) {
                  WhatsNewPicture.importLink => [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.lg,
                        vertical: AppSpace.sm,
                      ),
                      child: InputDecorator(
                        isEmpty: true,
                        decoration: InputDecoration(
                          hintText: t.importHint,
                          hintMaxLines: 1,
                          prefixIcon: const Icon(Icons.link),
                          border: OutlineInputBorder(borderRadius: radius),
                        ),
                      ),
                    ),
                    TrackTile(
                      track: const Track(
                        id: 'blue-hour',
                        name: 'Blue Hour',
                        artists: 'Hi-Res Trio',
                      ),
                      qualityHint: 'FLAC',
                      showPreview: false,
                      onDownload: () {},
                    ),
                  ],
                  WhatsNewPicture.downloadTags => [
                    SwitchListTile(
                      title: Text(t.downloadTagGenre),
                      value: true,
                      onChanged: (_) {},
                    ),
                    SwitchListTile(
                      title: Text(t.downloadTagComposer),
                      value: true,
                      onChanged: (_) {},
                    ),
                    SwitchListTile(
                      title: Text(t.downloadTagComment),
                      value: false,
                      onChanged: (_) {},
                    ),
                  ],
                  WhatsNewPicture.coverLed => [
                    CoverLead(
                      path: _cover,
                      artSpace: 96,
                      topShade: 0,
                      solidBottom: 24,
                      ground: Theme.of(context).colorScheme.surfaceContainerLowest,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.lg,
                          0,
                          AppSpace.lg,
                          AppSpace.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const BigText('Blue Hour', style: AppText.display),
                            const Text('Hi-Res Trio', style: AppText.body),
                            const SizedBox(height: AppSpace.md),
                            FilledButton.icon(
                              onPressed: () {},
                              icon: const Icon(Icons.download_outlined),
                              label: Text(t.downloadAll),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  WhatsNewPicture.cancelled => const [
                    QueueItem(
                      view: QueueItemView(
                        progress: DownloadProgress(
                          itemId: 'whats-new',
                          status: 'cancelled',
                          progress: 0.4,
                          bytesReceived: 0,
                        ),
                        track: Track(
                          id: 'blue-hour',
                          name: 'Blue Hour',
                          artists: 'Hi-Res Trio',
                          coverUrl: _cover,
                        ),
                      ),
                    ),
                  ],
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
