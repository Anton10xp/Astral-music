import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_musica/downloads.dart';
import 'package:minha_musica/library.dart';
import 'package:minha_musica/music_app.dart';
import 'package:minha_musica/playback.dart';
import 'package:minha_musica/connection.dart';
import 'package:minha_musica/astral_style.dart';

class IdleMusicHandler extends BaseAudioHandler implements MusicHandler {
  int previousCalls = 0;
  int nextCalls = 0;
  String? selectedId;

  @override
  Future<void> select(
    List<Track> tracks,
    Track track,
    Connection? connection,
  ) async {
    selectedId = track.id;
  }

  @override
  Future<void> skipToPrevious() async {
    previousCalls++;
  }

  @override
  Future<void> skipToNext() async {
    nextCalls++;
  }

  @override
  Future<void> pause() async =>
      playbackState.add(playbackState.value.copyWith(playing: false));

  @override
  Future<void> play() async =>
      playbackState.add(playbackState.value.copyWith(playing: true));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('controles e última faixa acessíveis em tela estreita', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final directory = Directory.systemTemp.createTempSync('astral-narrow');
    addTearDown(() => directory.deleteSync(recursive: true));
    late Library library;
    final tracks = List.generate(
      25,
      (i) => Track(
        id: 'track$i',
        title: 'Faixa de teste $i',
        artist: 'Artista',
        size: 4,
      ),
    );
    await tester.runAsync(() async {
      library = Library(directory);
      await library.load();
      await library.updateCatalog(tracks);
    });
    final handler = IdleMusicHandler();
    handler.mediaItem.add(
      const MediaItem(
        id: 'current',
        title: 'Uma música com um título bastante longo para esta tela',
        artist: 'Nome do artista',
      ),
    );
    handler.playbackState.add(PlaybackState(playing: true));
    await tester.pumpWidget(
      MaterialApp(
        theme: astralTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.3),
            padding: const EdgeInsets.only(bottom: 24),
          ),
          child: child!,
        ),
        home: MusicHome(
          library,
          Downloads(library, freeBytes: () async => 10000000),
          handler,
          null,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final tooltip in ['Faixa anterior', 'Pausar', 'Próxima faixa']) {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(handler.previousCalls, 1);
    expect(handler.nextCalls, 1);
    await tester.tap(find.text('Busca'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Faixa de teste 24'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Faixa de teste 24'));
    await tester.pumpAndSettle();
    expect(handler.selectedId, 'track24');
    expect(tester.takeException(), isNull);
  });

  testWidgets('o player continua acessível ao navegar fora das abas', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('mini-player');
    addTearDown(() => directory.deleteSync(recursive: true));
    late Library library;
    await tester.runAsync(() async {
      library = Library(directory);
      await library.load();
      await library.createPlaylist('Viagem', null);
    });
    final handler = IdleMusicHandler();
    await tester.pumpWidget(
      MaterialApp(
        home: MusicHome(
          library,
          Downloads(library, freeBytes: () async => 10000000),
          handler,
          null,
        ),
      ),
    );
    expect(find.byTooltip('Pausar'), findsNothing);
    handler.mediaItem.add(const MediaItem(id: 'one', title: 'Faixa atual'));
    handler.playbackState.add(PlaybackState(playing: true));
    await tester.pumpAndSettle();
    expect(find.text('Faixa atual'), findsOneWidget);
    for (final destination in ['Viagem', 'Músicas baixadas']) {
      await tester.tap(find.text(destination));
      await tester.pumpAndSettle();
      expect(find.text('Faixa atual'), findsOneWidget);
      await tester.tap(find.byTooltip('Faixa anterior'));
      await tester.tap(find.byTooltip('Próxima faixa'));
      await tester.tap(find.byTooltip('Pausar'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Reproduzir'), findsOneWidget);
      await tester.tap(find.byTooltip('Reproduzir'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Pausar'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
    expect(handler.previousCalls, 2);
    expect(handler.nextCalls, 2);
    await tester.tap(find.text('Minha biblioteca'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar playlist'));
    await tester.pumpAndSettle();
    expect(find.text('Faixa atual'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Conectar biblioteca'));
    await tester.pumpAndSettle();
    expect(find.text('Faixa atual'), findsOneWidget);
    handler.mediaItem.add(const MediaItem(id: 'two', title: 'Próxima faixa'));
    await tester.pumpAndSettle();
    expect(find.text('Próxima faixa'), findsOneWidget);
    expect(find.text('Faixa atual'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Próxima faixa'), findsOneWidget);
  });

  testWidgets(
    'a busca da playlist adiciona a faixa baixada e preserva a cópia',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('navigation');
      addTearDown(() => directory.deleteSync(recursive: true));
      late Library library;
      final track = Track(id: 'dreamer', title: 'Dreamer', artist: '', size: 4);
      late Playlist playlist;
      await tester.runAsync(() async {
        library = Library(directory);
        await library.load();
        await library.audioFile(track.id).writeAsBytes([1, 2, 3, 4]);
        await library.updateCatalog([track]);
        playlist = await library.createPlaylist('Viagem', null);
      });
      final downloads = Downloads(library, freeBytes: () async => 10000000);
      await tester.pumpWidget(
        MaterialApp(
          home: MusicHome(library, downloads, IdleMusicHandler(), null),
        ),
      );
      await tester.tap(find.text('Busca'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Baixada'), findsOneWidget);
      await tester.tap(find.text('Minha biblioteca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Viagem'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adicionar músicas'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void onSave() {
          if (!saved.isCompleted) saved.complete();
        }

        library.addListener(onSave);
        await tester.tap(find.byTooltip('Adicionar Dreamer'));
        await saved.future.timeout(const Duration(seconds: 5));
        library.removeListener(onSave);
      });
      await tester.pumpAndSettle();
      expect(playlist.trackIds, [track.id]);
      expect(find.byTooltip('Adicionada'), findsOneWidget);
      await tester.tap(find.text('Concluir'));
      await tester.pumpAndSettle();
      expect(find.text('Dreamer'), findsOneWidget);
      expect(library.downloaded, {track.id});
      await tester.runAsync(() async {
        final saved = Completer<void>();
        void onSave() => saved.complete();
        library.addListener(onSave);
        try {
          await tester.tap(find.byTooltip('Remover Dreamer da playlist'));
          await saved.future.timeout(const Duration(seconds: 5));
        } finally {
          library.removeListener(onSave);
        }
        final reopened = Library(directory);
        await reopened.load();
        expect(reopened.playlists.single.trackIds, isEmpty);
        expect(reopened.downloaded, {track.id});
        expect(reopened.tracks.single.id, track.id);
      });
      await tester.pumpAndSettle();
      expect(find.text('Esta playlist ainda está vazia.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Minha biblioteca'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Criar playlist'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(library.playlists.length, 1);
    },
  );
}
