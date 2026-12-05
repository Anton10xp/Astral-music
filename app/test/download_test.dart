import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:minha_musica/library.dart';
import 'package:minha_musica/downloads.dart';

void main() {
  test('libera o espaço de um download interrompido ao reabrir', () async {
    final directory = await Directory.systemTemp.createTemp('download-restart');
    addTearDown(() => directory.delete(recursive: true));
    final library = Library(directory);
    await library.load();
    final track = Track(id: 'dreamer', title: 'Dreamer', artist: '', size: 4);
    await library.updateCatalog([track]);
    final partial = File('${library.audioFile(track.id).path}.part');
    await partial.writeAsBytes([1, 2]);
    final reopened = Library(directory);
    await reopened.load();
    expect(await partial.exists(), false);
    expect(reopened.downloaded, isEmpty);
  });
  test(
    'downloads commit only complete bytes and reject duplicate work',
    () async {
      final directory = await Directory.systemTemp.createTemp('download-test');
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async {
        await server.close(force: true);
        await directory.delete(recursive: true);
      });
      int requests = 0;
      server.listen((request) async {
        requests++;
        request.response.add([1, 2, 3, 4]);
        await request.response.close();
      });
      final library = Library(directory);
      await library.load();
      final track = Track(id: 'test', title: 'Test', artist: '', size: 4);
      final downloads = Downloads(library, freeBytes: () async => 100000000);
      final uri = Uri.parse('http://127.0.0.1:${server.port}/test');
      await Future.wait([
        downloads.download(track, uri, 'token'),
        downloads.download(track, uri, 'token'),
      ]);
      expect(requests, 1);
      expect(await library.hasDownload(track), true);
      final truncated = Track(
        id: 'truncated',
        title: 'Test',
        artist: '',
        size: 8,
      );
      await expectLater(
        downloads.download(truncated, uri, 'token'),
        throwsException,
      );
      expect(await library.hasDownload(truncated), false);
      final fullDisk = Downloads(library, freeBytes: () async => 0);
      await expectLater(
        fullDisk.download(truncated, uri, 'token'),
        throwsException,
      );
      expect(requests, 2);
    },
  );
}
