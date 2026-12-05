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
  Future<void> download(Track track, Uri uri, String token) {
    final existing = _active[track.id];
    if (existing != null) return existing;
    final future = _fetch(track, uri, token).whenComplete(() {
      _active.remove(track.id);
      notifyListeners();
    });
    _active[track.id] = future;
    notifyListeners();
    return future;
  }

  Future<void> _fetch(Track track, Uri uri, String token) async {
    if (await library.hasDownload(track)) return library.refreshDownloads();
    if (await freeBytes() < track.size + 1024 * 1024) {
      throw Exception('Espaço insuficiente para baixar a música.');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    final target = library.audioFile(track.id);
    final temp = File('${target.path}.part');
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
      var count = 0;
      final out = await temp.open(mode: FileMode.write);
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 30),
        )) {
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
      client.close(force: true);
      if (await temp.exists()) await temp.delete();
    }
  }
}
