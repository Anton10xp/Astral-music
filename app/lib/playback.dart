import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'connection.dart';
import 'demo_library.dart';
import 'library.dart';

class MusicHandler extends BaseAudioHandler with SeekHandler {
  final Library library;
  final player = AudioPlayer(useProxyForRequestHeaders: false);
  MusicHandler(this.library) {
    player.playbackEventStream.listen(
      (_) => _publish(),
      onError: (Object error) {
        playbackState.add(
          playbackState.value.copyWith(
            processingState: AudioProcessingState.error,
            errorMessage: 'Falha na reprodução.',
          ),
        );
      },
    );
    player.currentIndexStream.listen((_) => _item());
    player.durationStream.listen((_) => _item());
    player.playingStream.listen((_) {
      _item();
      _publish();
    });
    player.processingStateStream.listen((state) {
      if (state == ProcessingState.ready) _item();
    });
  }
  String? _recorded;
  DemoLibrary? _demoLibrary;
  void _item() {
    final current = player.sequenceState.currentSource?.tag;
    if (current is! MediaItem) return;
    mediaItem.add(current.copyWith(duration: player.duration));
    final isDemo = current.extras?['demo'] == true;
    final historyKey = '${isDemo ? 'demo' : 'personal'}:${current.id}';
    if (player.playing &&
        player.processingState == ProcessingState.ready &&
        _recorded != historyKey) {
      _recorded = historyKey;
      final activeLibrary = isDemo ? _demoLibrary : library;
      if (activeLibrary != null) {
        unawaited(activeLibrary.recordPlay(current.id));
      }
    }
  }

  void _publish() {
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          player.playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: {MediaAction.seek},
        androidCompactActionIndices: [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: player.currentIndex,
      ),
    );
  }

  int _selection = 0;
  Future<void> select(
    List<Track> tracks,
    Track selected,
    Connection? connection,
  ) => _select(tracks, selected, library, connection);

  Future<void> selectDemo(
    List<Track> tracks,
    Track selected,
    DemoLibrary demo,
  ) {
    _demoLibrary = demo;
    return _select(tracks, selected, demo, null);
  }

  Future<void> finishDemo() async {
    _selection++;
    if (mediaItem.value?.extras?['demo'] == true) {
      await stop();
      mediaItem.add(null);
    }
  }

  Future<void> _select(
    List<Track> tracks,
    Track selected,
    Library sourceLibrary,
    Connection? connection,
  ) async {
    final ticket = ++_selection;
    final sources = <AudioSource>[];
    final items = <MediaItem>[];
    for (final track in tracks) {
      final local = await sourceLibrary.playableFile(track);
      if (local == null && connection == null) continue;
      final item = MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist.isEmpty ? null : track.artist,
        extras: sourceLibrary is DemoLibrary ? {'demo': true} : null,
      );
      items.add(item);
      sources.add(
        local != null
            ? AudioSource.file(local.path, tag: item)
            : AudioSource.uri(
                connection!.audio(track),
                tag: item,
                headers: {'Authorization': 'Bearer ${connection.token}'},
              ),
      );
    }
    if (ticket != _selection) return;
    final index = items.indexWhere((i) => i.id == selected.id);
    if (index < 0) {
      throw Exception('Conecte a biblioteca para tocar esta música.');
    }
    try {
      await player.setAudioSources(sources, initialIndex: index);
      if (ticket != _selection) return;
      queue.add(items);
      _item();
      unawaited(play().catchError((Object _) {}));
    } on PlayerInterruptedException {
      if (ticket == _selection) rethrow;
    }
  }

  @override
  Future<void> play() async {
    if (player.processingState == ProcessingState.completed) {
      await player.seek(Duration.zero, index: 0);
    }
    await player.play();
  }

  @override
  Future<void> pause() => player.pause();
  @override
  Future<void> seek(Duration position) => player.seek(position);
  @override
  Future<void> skipToNext() => player.seekToNext();
  @override
  Future<void> skipToPrevious() =>
      player.hasPrevious ? player.seekToPrevious() : player.seek(Duration.zero);
  @override
  Future<void> skipToQueueItem(int index) =>
      player.seek(Duration.zero, index: index);
  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}
