import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:minha_musica/demo_library.dart';
import 'package:minha_musica/downloads.dart';
import 'package:minha_musica/library.dart';
import 'package:minha_musica/music_app.dart';
import 'package:minha_musica/playback.dart';

class DemoTestHandler extends BaseAudioHandler implements MusicHandler {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a demonstração mostra faixas e salva uma cópia pelo botão +', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('demo-ui');
    addTearDown(() => directory.deleteSync(recursive: true));
    final demo = (await tester.runAsync(() => DemoLibrary.open(directory)))!;
    final downloads = Downloads(demo, freeBytes: () async => 10000000);
    await tester.pumpWidget(
      MaterialApp(home: MusicHome(demo, downloads, DemoTestHandler(), null)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Demonstração offline'), findsOneWidget);
    expect(find.byTooltip('Conectar biblioteca'), findsNothing);
    expect(find.text('Horizonte Azul'), findsOneWidget);
    await tester.runAsync(() async {
      final saved = Completer<void>();
      void onSave() {
        if (demo.downloaded.contains('orbita') &&
            !downloads.busy('orbita') &&
            !saved.isCompleted) {
          saved.complete();
        }
      }

      downloads.addListener(onSave);
      try {
        await tester.tap(find.byTooltip('Baixar Órbita'));
        await saved.future.timeout(const Duration(seconds: 5));
      } finally {
        downloads.removeListener(onSave);
      }
    });
    await tester.pumpAndSettle();
    expect(find.byTooltip('Baixada'), findsOneWidget);
  });

  test(
    'demo toca e salva arquivos locais sem acessar a biblioteca pessoal',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'astral-demo-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      final personal = Library(directory);
      await personal.load();
      final network = HttpOverrides.current;
      final demo = await HttpOverrides.runZoned(
        () => DemoLibrary.open(directory),
        createHttpClient: (_) => throw StateError('A demo tentou usar a rede'),
      );
      expect(demo.tracks, hasLength(2));
      final track = demo.tracks.first;
      final source = (await demo.playableFile(track))!;
      final audio = await source.readAsBytes();
      expect(String.fromCharCodes(audio.take(4)), 'RIFF');
      expect(audio.length, track.size);
      expect(await demo.hasDownload(track), isFalse);
      final downloads = Downloads(demo, freeBytes: () async => 10000000);
      await HttpOverrides.runZoned(
        () => downloads.saveLocal(track, source),
        createHttpClient: (_) => throw StateError('A cópia tentou usar a rede'),
      );
      final reopened = await DemoLibrary.open(directory);
      expect(reopened.downloaded, {track.id});
      expect(await reopened.audioFile(track.id).readAsBytes(), audio);
      await personal.load();
      expect(personal.tracks, isEmpty);
      expect(personal.downloaded, isEmpty);
      expect(HttpOverrides.current, network);
    },
  );
}
