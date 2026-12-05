import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'connection.dart';
import 'downloads.dart';
import 'library.dart';
import 'music_app.dart';
import 'playback.dart';
import 'astral_style.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final library = Library(await getApplicationSupportDirectory());
    await library.load();
    final handler = await AudioService.init(
      builder: () => MusicHandler(library),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'br.local.minha_musica.playback',
        androidNotificationChannelName: 'Reprodução de música',
        androidNotificationOngoing: true,
      ),
    );
    await (await AudioSession.instance).configure(
      const AudioSessionConfiguration.music(),
    );
    Connection? connection;
    try {
      connection = await Connection.restore();
    } on PlatformException {
      connection = null;
    }
    const storage = MethodChannel('br.local.minha_musica/storage');
    final downloads = Downloads(
      library,
      freeBytes: () async =>
          (await storage.invokeMethod<int>('freeBytes')) ?? 0,
    );
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Astral music',
        theme: astralTheme(),
        home: MusicHome(library, downloads, handler, connection),
      ),
    );
  } catch (e, stack) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
    runApp(
      const MaterialApp(
        title: 'Astral music',
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Text(
                'Não foi possível abrir a biblioteca. Feche e abra o aplicativo novamente.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
