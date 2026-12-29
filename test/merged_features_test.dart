import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zakstreamer/favorites_service.dart';
import 'package:zakstreamer/layout.dart';
import 'package:zakstreamer/now_playing.dart';
import 'package:zakstreamer/page_manager.dart';
import 'package:zakstreamer/recently_played_service.dart';
import 'package:zakstreamer/schedule_service.dart';
import 'package:zakstreamer/service_locator.dart';
import 'package:zakstreamer/statistics_repository.dart';
import 'package:zakstreamer/statistics_service.dart';

class _Audio extends BaseAudioHandler {}

class _Schedule extends ScheduleService {
  bool empty = false;
  @override
  Future<Map<String, List<ScheduleEntry>>> fetchSchedule() async => empty
      ? {}
      : {
          for (int i = 1; i <= 7; i++)
            'Day $i': [
              ScheduleEntry(
                time: '00:00 - 23:59',
                title: 'Audycja',
                hosts: 'Studio',
              ),
            ],
        };
}

class _History extends RecentlyPlayedService {
  @override
  Future<List<RecentlyPlayedEntry>> fetchRecentlyPlayed() async => [
    RecentlyPlayedEntry(time: '12:00', artist: 'Test', title: 'Utwór'),
  ];
}

void main() {
  Future<void> initServices() async {
    SharedPreferences.setMockInitialValues({});
    final audio = _Audio();
    getIt.registerSingleton<AudioHandler>(audio);
    getIt.registerSingleton<ScheduleService>(_Schedule());
    getIt.registerSingleton<RecentlyPlayedService>(_History());
    getIt.registerSingleton<NowPlaying>(NowPlaying());
    getIt.registerSingleton<PageManager>(PageManager());
    final favorites = FavoritesService();
    await favorites.init();
    getIt.registerSingleton<FavoritesService>(favorites);
    getIt.registerSingleton<StatisticsService>(
      StatisticsService(StatisticsRepository(), audio),
    );
  }

  tearDown(() => getIt.reset());
  test('empty weekly schedule does not crash the player', () async {
    await initServices();
    (getIt<ScheduleService>() as _Schedule).empty = true;
    final now = getIt<NowPlaying>();
    await now.updateNowPlaying();
    expect(now.nowPlayingNotifier.value, NowPlayingState.inactive);
  });
  testWidgets('Player, menu, history, contact, statistics and favorites', (
    t,
  ) async {
    await initServices();
    await t.binding.setSurfaceSize(const Size(360, 740));
    final now = getIt<NowPlaying>();
    now.nowPlayingNotifier.value = NowPlayingState.active;
    await t.pumpWidget(const MaterialApp(home: MainLayout()));
    expect(find.text('Alternatywa na żywo'), findsOneWidget);
    now.nowPlayingContents.value = ScheduleEntry(
      time: '00:00 - 23:59',
      title: 'Bardzo długa nazwa audycji testowej z dodatkowymi znakami',
      hosts: 'Studio',
    );
    await t.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await t.tap(find.byType(PopupMenuButton<String>));
    await t.pumpAndSettle();
    expect(find.text('Zgłoś problem'), findsOneWidget);
    expect(find.text('Udostępnij audycję'), findsOneWidget);
    await t.tapAt(const Offset(10, 600));
    await t.pumpAndSettle();
    await t.tap(find.text('OSTATNIO GRANE'));
    await t.pumpAndSettle();
    expect(find.text('Utwór'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.binding.setSurfaceSize(const Size(740, 360));
    await t.pumpAndSettle();
    expect(find.text('OSTATNIO GRANE'), findsOneWidget);
    await t.binding.setSurfaceSize(const Size(360, 740));
    await t.pumpAndSettle();
    for (final item in {
      Icons.phone_outlined: 'Kontakt',
      Icons.more_horiz_outlined: 'O nas',
      Icons.bar_chart_outlined: 'Statystyki',
      Icons.calendar_today_outlined: 'Audycja',
    }.entries) {
      await t.tap(find.byIcon(item.key));
      await t.pumpAndSettle();
      expect(find.text(item.value), findsWidgets);
    }
    await t.tap(find.byIcon(Icons.favorite_border).first);
    await t.pumpAndSettle();
    expect(getIt<FavoritesService>().isFavorite('Audycja'), isTrue);
  });
  testWidgets('Ready playback counts toward session and total time', (t) async {
    await initServices();
    final stats = getIt<StatisticsService>();
    await stats.init();
    final audio = getIt<AudioHandler>() as _Audio;
    audio.playbackState.add(
      PlaybackState(playing: true, processingState: AudioProcessingState.ready),
    );
    await t.pump();
    await t.pump(const Duration(seconds: 65));
    audio.playbackState.add(PlaybackState());
    await t.pump();
    expect(await stats.getTotalListeningTime(), 65);
    expect(await stats.getLongestSession(), 65);
    expect(await stats.getShortestSession(), 65);
    await stats.dispose();
  });
}
