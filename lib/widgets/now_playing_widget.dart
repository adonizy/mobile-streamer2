import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:zakstreamer/now_playing.dart';
import 'package:zakstreamer/schedule_service.dart';
import 'package:zakstreamer/service_locator.dart';
import 'package:zakstreamer/widgets/show_progress_bar.dart';

class NowPlayingWidget extends StatelessWidget {
  const NowPlayingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<NowPlaying>();

    return ValueListenableBuilder<NowPlayingState>(
      valueListenable: pageManager.nowPlayingNotifier,
      builder: (_, nowPlaying, _) {
        switch (nowPlaying) {
          case NowPlayingState.loading:
            return Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            );
          case NowPlayingState.inactive:
            return Container();
          case NowPlayingState.active:
            return NowPlayingActiveWidget();
        }
      },
    );
  }
}

class NowPlayingActiveWidget extends NowPlayingWidget {
  const NowPlayingActiveWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<NowPlaying>();

    return ValueListenableBuilder<ScheduleEntry?>(
      valueListenable: pageManager.nowPlayingContents,
      builder: (_, nowPlaying, _) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 750),
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Column(
              key: ValueKey(nowPlaying?.title),
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 48),
                    Expanded(
                      child: Text(
                        'TERAZ GRAMY',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium!
                            .copyWith(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'share',
                          child: Text('Udostępnij audycję'),
                        ),
                        PopupMenuItem(
                          value: 'report',
                          child: Text('Zgłoś problem'),
                        ),
                      ],
                      onSelected: (action) async {
                        if (action == 'share') {
                          final box = context.findRenderObject() as RenderBox;
                          final title =
                              nowPlaying?.title ?? 'Alternatywa na żywo';
                          await SharePlus.instance.share(
                            ShareParams(
                              text:
                                  'Słucham właśnie „$title” w Studenckim Radiu ŻAK PŁ! Dołącz do mnie na 88,8 MHz!',
                              sharePositionOrigin:
                                  box.localToGlobal(Offset.zero) & box.size,
                            ),
                          );
                        } else if (!await launchUrl(
                              Uri.parse(
                                'https://github.com/radio-zak/mobile-streamer/issues/new',
                              ),
                            ) &&
                            context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Nie można otworzyć formularza.'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  nowPlaying?.title ?? 'Alternatywa na żywo',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (nowPlaying != null && nowPlaying.hosts.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Prowadzący: ${nowPlaying.hosts}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                if (nowPlaying != null) ShowProgressBar(entry: nowPlaying),
              ],
            ),
          ),
        );
      },
    );
  }
}
