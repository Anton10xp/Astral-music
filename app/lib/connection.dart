import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'library.dart';

class Connection {
  final Uri base;
  final String token;
  Connection(String url, String credential)
    : base = Uri.parse(url.trim()),
      token = credential.trim() {
    if (base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        token.isEmpty) {
      throw const FormatException(
        'Informe o endereço HTTPS do serviço e o código de acesso.',
      );
    }
  }
  static const _store = FlutterSecureStorage();
  static Future<Connection?> restore() async {
    final value = await _store.read(key: 'connection');
    if (value == null) return null;
    final data = jsonDecode(value);
    return Connection(data['url'], data['token']);
  }

  Future<void> save() => _store.write(
    key: 'connection',
    value: jsonEncode({'url': base.toString(), 'token': token}),
  );
  Uri audio(Track track) => base.resolve('/tracks/${track.id}');
  Future<List<Track>> catalog() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(base.resolve('/catalog'));
      req.followRedirects = false;
      req.headers.set('Authorization', 'Bearer $token');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode == 401) throw Exception('Código de acesso recusado.');
      if (res.statusCode != 200) {
        throw Exception('Catálogo indisponível (HTTP ${res.statusCode}).');
      }
      final data =
          jsonDecode(
                await utf8.decoder
                    .bind(res.timeout(const Duration(seconds: 15)))
                    .join(),
              )
              as List;
      return [for (final item in data) Track.fromJson(item)];
    } finally {
      client.close(force: true);
    }
  }
}
