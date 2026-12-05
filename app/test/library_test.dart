import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:minha_musica/library.dart';

void main() {
  test(
    'playlist and history survive reopening without duplicate songs',
    () async {
      final directory = await Directory.systemTemp.createTemp('music-test');
      addTearDown(() => directory.delete(recursive: true));
      final library = Library(directory);
      await library.load();
      final playlist = await library.createPlaylist('Viagem', null);
      await library.addToPlaylist(playlist.id, 'dreamer');
      await library.addToPlaylist(playlist.id, 'dreamer');
      await library.recordPlay('dreamer');
      final reopened = Library(directory);
      await reopened.load();
      expect(reopened.playlists.single.trackIds, ['dreamer']);
      expect(reopened.recent, ['dreamer']);
      await expectLater(
        library.createPlaylist('  ', null),
        throwsArgumentError,
      );
    },
  );
  test('partial or missing files never count as downloads', () async {
    final directory = await Directory.systemTemp.createTemp('music-test');
    addTearDown(() => directory.delete(recursive: true));
    final library = Library(directory);
    await library.load();
    await library.updateCatalog([
      Track(id: 'test', title: 'Test', artist: '', size: 4),
    ]);
    await library.audioFile('test').writeAsBytes([1, 2]);
    expect(await library.hasDownload(library.tracks.single), false);
    await library.audioFile('test').writeAsBytes([1, 2, 3, 4]);
    expect(await library.hasDownload(library.tracks.single), true);
    await library.audioFile('test').delete();
    expect(await library.hasDownload(library.tracks.single), false);
  });
  test('falha ao salvar permite repetir a adição à playlist', () async {
    final directory = await Directory.systemTemp.createTemp('music-retry');
    addTearDown(() => directory.delete(recursive: true));
    final library = Library(directory);
    await library.load();
    final playlist = await library.createPlaylist('Viagem', null);
    final obstacle = await Directory(library.file('library.tmp').path).create();
    await expectLater(
      library.addToPlaylist(playlist.id, 'dreamer'),
      throwsA(isA<FileSystemException>()),
    );
    expect(playlist.trackIds, isEmpty);
    await obstacle.delete();
    await Future.wait([
      library.addToPlaylist(playlist.id, 'dreamer'),
      library.addToPlaylist(playlist.id, 'dreamer'),
    ]);
    final reopened = Library(directory);
    await reopened.load();
    expect(reopened.playlists.single.trackIds, ['dreamer']);
  });
}
