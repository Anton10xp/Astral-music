import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class Track {
  final String id, title, artist;
  final int size;
  Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.size,
  }) {
    if (!RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(id) ||
        size <= 0 ||
        title.isEmpty) {
      throw const FormatException('Faixa inválida');
    }
  }
  factory Track.fromJson(Map<String, dynamic> m) => Track(
    id: m['id'],
    title: m['title'],
    artist: m['artist'],
    size: m['size'],
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'artist': artist,
    'size': size,
  };
}

class Playlist {
  final String id, name;
  final List<String> trackIds;
  final String? cover;
  Playlist(this.id, this.name, this.cover, this.trackIds);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'cover': cover,
    'tracks': trackIds,
  };
}

class Library extends ChangeNotifier {
  final Directory directory;
  Library(this.directory);
  List<Track> tracks = [];
  List<String> recent = [];
  List<Playlist> playlists = [];
  Set<String> downloaded = {};
  Future<void> _pending = Future.value();
  File file(String name) => File('${directory.path}/$name');
  File audioFile(String id) => file('$id.mp3');
  Future<File?> playableFile(Track track) async =>
      await hasDownload(track) ? audioFile(track.id) : null;
  Future<void> load() async {
    await directory.create(recursive: true);
    final state = file('library.json');
    if (await state.exists()) {
      final data = jsonDecode(await state.readAsString());
      tracks = [for (final row in data['tracks']) Track.fromJson(row)];
      recent = List<String>.from(data['recent']);
      playlists = [
        for (final row in data['playlists'])
          Playlist(
            row['id'],
            row['name'],
            row['cover'],
            List<String>.from(row['tracks']),
          ),
      ];
    }
    for (final track in tracks) {
      final partial = File('${audioFile(track.id).path}.part');
      if (await partial.exists()) await partial.delete();
    }
    await refreshDownloads();
  }

  Future<void> refreshDownloads() async {
    final found = <String>{};
    for (final track in tracks) {
      if (await hasDownload(track)) found.add(track.id);
    }
    downloaded = found;
    notifyListeners();
  }

  Future<bool> hasDownload(Track track) async {
    final stat = await audioFile(track.id).stat();
    return stat.type == FileSystemEntityType.file && stat.size == track.size;
  }

  Future<void> _change(Future<void> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.catchError((Object _) {});
    return result;
  }

  Future<void> _save({
    List<Track>? nextTracks,
    List<String>? nextRecent,
    List<Playlist>? nextPlaylists,
  }) async {
    final json = jsonEncode({
      'tracks': nextTracks ?? tracks,
      'recent': nextRecent ?? recent,
      'playlists': nextPlaylists ?? playlists,
    });
    final temp = await file('library.tmp').writeAsString(json, flush: true);
    await temp.rename(file('library.json').path);
  }

  Future<void> updateCatalog(List<Track> catalog) async {
    final ids = catalog.map((t) => t.id).toSet();
    await _change(() async {
      final next = [
        ...catalog,
        ...tracks.where(
          (t) => !ids.contains(t.id) && downloaded.contains(t.id),
        ),
      ];
      await _save(nextTracks: next);
      tracks = next;
      await refreshDownloads();
    });
  }

  Future<Playlist> createPlaylist(String name, File? photo) async {
    if (name.trim().isEmpty) throw ArgumentError('Escolha um nome.');
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final cover = photo == null ? null : 'cover-$id';
    if (cover != null) await photo!.copy(file(cover).path);
    final playlist = Playlist(id, name.trim(), cover, []);
    try {
      await _change(() async {
        final next = [...playlists, playlist];
        await _save(nextPlaylists: next);
        playlists = next;
        notifyListeners();
      });
    } catch (_) {
      if (cover != null) await file(cover).delete();
      rethrow;
    }
    return playlist;
  }

  Future<void> addToPlaylist(String playlistId, String trackId) =>
      _setPlaylistMembership(playlistId, trackId, included: true);

  Future<void> removeFromPlaylist(String playlistId, String trackId) =>
      _setPlaylistMembership(playlistId, trackId, included: false);

  Future<void> _setPlaylistMembership(
    String playlistId,
    String trackId, {
    required bool included,
  }) => _change(() async {
    final playlist = playlists.firstWhere((p) => p.id == playlistId);
    if (playlist.trackIds.contains(trackId) == included) return;
    final updated = Playlist(playlist.id, playlist.name, playlist.cover, [
      ...playlist.trackIds.where((id) => id != trackId),
      if (included) trackId,
    ]);
    await _save(
      nextPlaylists: [for (final p in playlists) p == playlist ? updated : p],
    );
    playlist.trackIds
      ..clear()
      ..addAll(updated.trackIds);
    notifyListeners();
  });

  Future<void> recordPlay(String id) => _change(() async {
    final next = [id, ...recent.where((e) => e != id).take(99)];
    await _save(nextRecent: next);
    recent = next;
    notifyListeners();
  });
}
