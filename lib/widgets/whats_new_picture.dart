import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/track.dart';
import '../models/whats_new.dart';
import '../theme/app_tokens.dart';
import 'track_tile.dart';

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
                      qualityHint: 'FLAC 24/96',
                      showPreview: false,
                      onDownload: () {},
                    ),
                    TrackTile(
                      track: const Track(
                        id: 'night-train',
                        name: 'Night Train',
                        artists: 'Hi-Res Trio',
                      ),
                      qualityHint: 'FLAC 16/44.1',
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
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
