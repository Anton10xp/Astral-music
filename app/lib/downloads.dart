import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'library.dart';

class Downloads extends ChangeNotifier {
  final Library library;
  final Future<int> Function() freeBytes;
  Downloads(this.library, {required this.freeBytes});
  final _active = <String, Future<void>>{};
  bool busy(String id) => _active.containsKey(id);
  Future<void> download(Track track, Uri uri, String token) =>
      _start(track, () => _fetch(track, uri, token));

  Future<void> saveLocal(Track track, File source) =>
      _start(track, () => _save(track, source.openRead()));

  Future<void> _start(Track track, Future<void> Function() transfer) {
    final existing = _active[track.id];
    if (existing != null) return existing;
    final future = _prepare(track, transfer).whenComplete(() {
      _active.remove(track.id);
      notifyListeners();
    });
    _active[track.id] = future;
    notifyListeners();
    return future;
  }

  Future<void> _prepare(Track track, Future<void> Function() transfer) async {
    if (await library.hasDownload(track)) return library.refreshDownloads();
    if (await freeBytes() < track.size + 1024 * 1024) {
      throw Exception('Espaço insuficiente para baixar a música.');
    }
    await transfer();
  }

  Future<void> _fetch(Track track, Uri uri, String token) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.followRedirects = false;
      request.headers.set('Authorization', 'Bearer $token');
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) {
        throw Exception('Falha no download (HTTP ${response.statusCode}).');
      }
      await _save(track, response.timeout(const Duration(seconds: 30)));
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _save(Track track, Stream<List<int>> bytes) async {
    final target = library.audioFile(track.id);
    final temp = File('${target.path}.part');
    try {
      var count = 0;
      final out = await temp.open(mode: FileMode.write);
      try {
        await for (final chunk in bytes) {
          count += chunk.length;
          if (count > track.size) {
            throw Exception('Tamanho diferente do catálogo.');
          }
          await out.writeFrom(chunk);
        }
        if (count != track.size) throw Exception('Download incompleto.');
        await out.flush();
      } finally {
        await out.close();
      }
      await temp.rename(target.path);
      await library.refreshDownloads();
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }
}
