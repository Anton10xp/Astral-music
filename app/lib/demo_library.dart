import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'library.dart';

class DemoLibrary extends Library {
  DemoLibrary._(super.directory);

  static Future<DemoLibrary> open(Directory parent) async {
    final library = DemoLibrary._(Directory('${parent.path}/demo-v1'));
    await library.load();
    final sources = [
      ('orbita', 'Órbita', [60, 64, 67, 71, 67, 64, 62, 67]),
      ('horizonte', 'Horizonte Azul', [57, 60, 64, 67, 65, 64, 60, 55]),
    ];
    final catalog = <Track>[];
    for (final (id, title, notes) in sources) {
      final source = library._source(id);
      if ((await source.stat()).size != _fileSize) {
        final temporary = await library
            .file('$id.source.tmp')
            .writeAsBytes(_render(notes), flush: true);
        await temporary.rename(source.path);
      }
      catalog.add(
        Track(id: id, title: title, artist: 'Astral Demo', size: _fileSize),
      );
    }
    await library.updateCatalog(catalog);
    return library;
  }

  File _source(String id) => file('$id.source.wav');
  @override
  File audioFile(String id) => file('$id.wav');

  @override
  Future<File?> playableFile(Track track) async {
    final saved = await super.playableFile(track);
    if (saved != null) return saved;
    final source = _source(track.id);
    return (await source.stat()).size == track.size ? source : null;
  }
}

const _rate = 16000;
const _step = _rate ~/ 2;
const _samples = 24 * _step;
const _fileSize = 44 + 2 * _samples;

Uint8List _render(List<int> notes) {
  final wave = ByteData(_fileSize);
  final bytes = wave.buffer.asUint8List();
  bytes.setRange(0, 4, 'RIFF'.codeUnits);
  wave.setUint32(4, _fileSize - 8, Endian.little);
  bytes.setRange(8, 16, 'WAVEfmt '.codeUnits);
  wave.setUint32(16, 16, Endian.little);
  wave.setUint16(20, 1, Endian.little);
  wave.setUint16(22, 1, Endian.little);
  wave.setUint32(24, _rate, Endian.little);
  wave.setUint32(28, 2 * _rate, Endian.little);
  wave.setUint16(32, 2, Endian.little);
  wave.setUint16(34, 16, Endian.little);
  bytes.setRange(36, 40, 'data'.codeUnits);
  wave.setUint32(40, 2 * _samples, Endian.little);
  final frequencies = [
    for (final note in notes) 440 * pow(2, (note - 69) / 12),
  ];
  for (var i = 0; i < _samples; i++) {
    final step = i ~/ _step;
    final elapsed = (i % _step) / _rate;
    final envelope =
        min(elapsed * 100, 1) *
        exp(-4 * elapsed) *
        min((0.5 - elapsed) * 50, 1);
    final phase = 2 * pi * frequencies[step % notes.length] * elapsed;
    final sample = (8500 * envelope * (sin(phase) + 0.2 * sin(2 * phase)))
        .round();
    wave.setInt16(44 + 2 * i, sample, Endian.little);
  }
  return bytes;
}
