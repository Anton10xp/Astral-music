import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'connection.dart';
import 'demo_library.dart';
import 'downloads.dart';
import 'forms.dart';
import 'library.dart';
import 'playback.dart';
import 'astral_style.dart';

class MusicHome extends StatefulWidget {
  final Library library;
  final Downloads downloads;
  final MusicHandler handler;
  final Connection? initialConnection;
  const MusicHome(
    this.library,
    this.downloads,
    this.handler,
    this.initialConnection, {
    super.key,
  });
  @override
  State<MusicHome> createState() => _MusicHomeState();
}

class _MusicHomeState extends State<MusicHome> {
  Library get lib => widget.library;
  MusicHandler get audio => widget.handler;
  late Connection? connection = widget.initialConnection;
  final query = TextEditingController();
  late int tab = isDemo ? 1 : 0;
  bool openingDemo = false;
  bool get isDemo => lib is DemoLibrary;
  Playlist? adding;
  String? syncError;
  @override
  void initState() {
    super.initState();
    if (connection != null) unawaited(sync());
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> sync() async {
    final current = connection;
    if (current == null) return;
    try {
      final tracks = await current.catalog();
      if (current != connection) return;
      await lib.updateCatalog(tracks);
      if (mounted) setState(() => syncError = null);
    } catch (_) {
      if (mounted && current == connection) {
        setState(
          () => syncError =
              'Catálogo sem atualização. Suas músicas baixadas continuam disponíveis.',
        );
      }
    }
  }

  void connect() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ConnectionForm(connection, (next) async {
        final tracks = await next.catalog();
        await next.save();
        if (mounted) {
          setState(() {
            connection = next;
            syncError = null;
          });
        }
        await lib.updateCatalog(tracks);
      }, bottomBar: miniPlayer()),
    ),
  );

  Future<void> openDemo() async {
    if (openingDemo) return;
    setState(() => openingDemo = true);
    try {
      final demo = await DemoLibrary.open(lib.directory);
      if (audio.playbackState.value.playing) await audio.pause();
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => MusicHome(
            demo,
            Downloads(demo, freeBytes: widget.downloads.freeBytes),
            audio,
            null,
          ),
        ),
      );
      await audio.finishDemo();
    } catch (_) {
      tell('Não foi possível abrir a demonstração.');
    } finally {
      if (mounted) setState(() => openingDemo = false);
    }
  }

  void tell(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> play(List<Track> queue, Track t) async {
    try {
      final library = lib;
      if (library is DemoLibrary) {
        await audio.selectDemo(queue, t, library);
      } else {
        await audio.select(queue, t, connection);
      }
    } catch (_) {
      tell(
        'Não foi possível tocar ${t.title}. Confira a conexão ou a cópia baixada.',
      );
    }
  }

  Future<void> download(Track t) async {
    final c = connection;
    if (!isDemo && c == null) {
      connect();
      return;
    }
    try {
      if (isDemo) {
        final file = await lib.playableFile(t);
        if (file == null) {
          throw Exception('Faixa de demonstração indisponível.');
        }
        await widget.downloads.saveLocal(t, file);
      } else {
        await widget.downloads.download(t, c!.audio(t), c.token);
      }
      tell('${t.title} está em Músicas baixadas.');
    } catch (e) {
      tell(e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> add(Playlist p, String id) async {
    try {
      await lib.addToPlaylist(p.id, id);
      tell('Música em ${p.name}.');
    } catch (_) {
      tell('Não foi possível salvar a playlist.');
    }
  }

  Future<Playlist?> create() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PlaylistForm(lib, bottomBar: miniPlayer()),
    ),
  );

  Future<void> remove(Playlist playlist, Track track) async {
    try {
      await lib.removeFromPlaylist(playlist.id, track.id);
    } catch (_) {
      tell('Não foi possível remover a faixa da playlist.');
    }
  }

  Future<void> chooseList(MediaItem item) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Adicionar à playlist',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            for (final p in lib.playlists)
              ListTile(
                title: Text(p.name),
                leading: const Icon(Icons.queue_music),
                onTap: () => Navigator.pop(ctx, p.id),
              ),
            ListTile(
              title: const Text('Criar playlist'),
              leading: const Icon(Icons.add),
              onTap: () => Navigator.pop(ctx, 'new'),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    final playlist = selected == 'new'
        ? await create()
        : lib.playlists.firstWhere((p) => p.id == selected);
    if (playlist != null) await add(playlist, item.id);
  }

  void openPlayer() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => NowPlaying(audio, chooseList)),
  );
  Widget miniPlayer({bool bottomInset = true}) => StreamBuilder<MediaItem?>(
    stream: audio.mediaItem,
    initialData: audio.mediaItem.value,
    builder: (_, snap) =>
        snap.data == null || (snap.data!.extras?['demo'] == true) != isDemo
        ? const SizedBox.shrink()
        : SafeArea(
            top: false,
            bottom: bottomInset,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xff302650), Color(0xff172953)],
                ),
                border: Border.all(color: const Color(0x224f71cf)),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: openPlayer,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const AstralMark(size: 36),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                snap.data!.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (snap.data!.artist?.isNotEmpty == true)
                                Text(
                                  snap.data!.artist!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Color(0xffc2c3db),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Faixa anterior',
                          onPressed: audio.skipToPrevious,
                          icon: const Icon(Icons.skip_previous),
                        ),
                        PlayButton(audio, filled: true),
                        IconButton(
                          tooltip: 'Próxima faixa',
                          onPressed: audio.skipToNext,
                          icon: const Icon(Icons.skip_next),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
  );

  void openPlaylist(Playlist? p) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (ctx) => ListenableBuilder(
        listenable: lib,
        builder: (_, _) {
          final list = p == null
              ? lib.tracks.where((t) => lib.downloaded.contains(t.id)).toList()
              : ordered(p.trackIds);
          return AstralScaffold(
            appBar: AppBar(title: Text(p?.name ?? 'Músicas baixadas')),
            bottomNavigationBar: miniPlayer(),
            body: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: AstralCover(
                      file: p?.cover == null ? null : lib.file(p!.cover!),
                      size: 168,
                      icon: p == null ? Icons.download_rounded : null,
                    ),
                  ),
                ),
                Text(
                  '${list.length} faixa(s)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xffb9bbce)),
                ),
                const SizedBox(height: 16),
                if (p != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: FilledButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar músicas'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() {
                          tab = 1;
                          adding = p;
                          query.clear();
                        });
                      },
                    ),
                  ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      p == null
                          ? 'Toque no + ao lado de uma música na Busca para baixar.'
                          : 'Esta playlist ainda está vazia.',
                    ),
                  ),
                for (final t in list)
                  trackRow(
                    t,
                    list,
                    playlistAction: p == null
                        ? null
                        : IconButton(
                            tooltip: 'Remover ${t.title} da playlist',
                            onPressed: () => remove(p, t),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    ),
  );
  List<Track> ordered(List<String> ids) {
    final byId = {for (final t in lib.tracks) t.id: t};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Widget trackRow(
    Track t,
    List<Track> list, {
    Playlist? target,
    Widget? playlistAction,
  }) {
    final done =
        target?.trackIds.contains(t.id) ?? lib.downloaded.contains(t.id);
    final action = widget.downloads.busy(t.id) && target == null
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : IconButton(
            tooltip: done
                ? (target == null ? 'Baixada' : 'Adicionada')
                : (target == null
                      ? 'Baixar ${t.title}'
                      : 'Adicionar ${t.title}'),
            icon: Icon(done ? Icons.check : Icons.add),
            onPressed: done
                ? null
                : () => target == null ? download(t) : add(target, t.id),
          );
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const AstralCover(size: 44, icon: Icons.music_note_rounded),
      title: Text(
        t.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: t.artist.isEmpty
          ? null
          : Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => play(list, t),
      trailing: playlistAction == null
          ? action
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [action, playlistAction],
            ),
    );
  }

  Widget playlistTile(Playlist? p) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Material(
      color: const Color(0x661e2039),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        leading: AstralCover(
          file: p?.cover == null ? null : lib.file(p!.cover!),
          icon: p == null ? Icons.download_rounded : null,
        ),
        title: Text(
          p?.name ?? 'Músicas baixadas',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${p?.trackIds.length ?? lib.downloaded.length} faixa(s)',
        ),
        trailing: const Icon(Icons.chevron_right_rounded, size: 20),
        onTap: () => openPlaylist(p),
      ),
    ),
  );
  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );
  List<Widget> get search {
    final term = query.text.trim().toLowerCase();
    final results = lib.tracks
        .where((t) => '${t.title} ${t.artist}'.toLowerCase().contains(term))
        .toList();
    final target = adding;
    final visible = target == null
        ? results
        : [
            ...results.where((t) => lib.downloaded.contains(t.id)),
            ...results.where((t) => !lib.downloaded.contains(t.id)),
          ];
    return [
      if (target != null)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Adicionar a ${target.name}'),
          trailing: TextButton(
            onPressed: () {
              setState(() => adding = null);
              openPlaylist(target);
            },
            child: const Text('Concluir'),
          ),
        ),
      TextField(
        controller: query,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          labelText: 'Buscar música ou artista',
        ),
      ),
      if (visible.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Text(
            term.isEmpty
                ? 'Nenhuma música no catálogo.'
                : 'Nenhuma música encontrada.',
          ),
        ),
      for (final t in visible) trackRow(t, visible, target: target),
    ];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([lib, widget.downloads]),
    builder: (_, _) => AstralScaffold(
      appBar: AppBar(
        leading: isDemo
            ? const BackButton()
            : const Padding(
                padding: EdgeInsets.only(left: 12),
                child: AstralMark(),
              ),
        titleSpacing: 8,
        title: Text(
          isDemo
              ? 'Demonstração offline'
              : ['Início', 'Busca', 'Minha biblioteca'][tab],
        ),
        actions: [
          if (!isDemo)
            IconButton(
              tooltip: 'Conectar biblioteca',
              onPressed: connect,
              icon: const Icon(Icons.cloud_outlined),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: sync,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (!isDemo && (tab == 0 || (connection == null && tab == 1)))
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: openingDemo ? null : openDemo,
                    icon: const Icon(Icons.play_arrow),
                    label: Text(openingDemo ? 'Abrindo…' : 'Testar sem conta'),
                  ),
                ),
              if (!isDemo && connection == null && tab != 2)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: connect,
                    icon: const Icon(Icons.cloud_outlined),
                    label: const Text('Conectar biblioteca'),
                  ),
                ),
              if (syncError != null) Text(syncError!),
              if (tab == 0) ...[
                heading('Ouvidas recentemente'),
                if (ordered(lib.recent).isEmpty)
                  const Text('As músicas que você tocar aparecem aqui.'),
                for (final t in ordered(lib.recent))
                  trackRow(t, ordered(lib.recent)),
                heading('Minhas playlists'),
                playlistTile(null),
                for (final p in lib.playlists) playlistTile(p),
              ] else if (tab == 1)
                ...search
              else ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: create,
                    icon: const Icon(Icons.add),
                    label: const Text('Criar playlist'),
                  ),
                ),
                playlistTile(null),
                for (final p in lib.playlists) playlistTile(p),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          miniPlayer(bottomInset: false),
          NavigationBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            selectedIndex: tab,
            onDestinationSelected: (index) => setState(() {
              tab = index;
              adding = null;
            }),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Início',
              ),
              NavigationDestination(icon: Icon(Icons.search), label: 'Busca'),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                selectedIcon: Icon(Icons.library_music_rounded),
                label: 'Minha biblioteca',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class PlayButton extends StatelessWidget {
  final MusicHandler audio;
  final bool filled;
  final bool large;
  const PlayButton(
    this.audio, {
    super.key,
    this.filled = false,
    this.large = false,
  });
  @override
  Widget build(BuildContext context) => StreamBuilder<PlaybackState>(
    stream: audio.playbackState,
    initialData: audio.playbackState.value,
    builder: (_, s) {
      final playing =
          s.data?.playing == true &&
          s.data?.processingState != AudioProcessingState.completed;
      return IconButton(
        style: IconButton.styleFrom(
          backgroundColor: filled ? const Color(0xffdce3ff) : null,
          foregroundColor: filled ? const Color(0xff141834) : null,
          minimumSize: large ? const Size(72, 72) : const Size(48, 48),
        ),
        iconSize: large ? 38 : 24,
        tooltip: playing ? 'Pausar' : 'Reproduzir',
        onPressed: playing ? audio.pause : audio.play,
        icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
      );
    },
  );
}

class NowPlaying extends StatelessWidget {
  final MusicHandler audio;
  final Future<void> Function(MediaItem) choose;
  const NowPlaying(this.audio, this.choose, {super.key});
  String time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => StreamBuilder<MediaItem?>(
    stream: audio.mediaItem,
    initialData: audio.mediaItem.value,
    builder: (_, s) {
      final item = s.data;
      return AstralScaffold(
        appBar: AppBar(
          title: const Text('Tocando agora'),
          actions: [
            if (item != null)
              PopupMenuButton<String>(
                tooltip: 'Opções da música',
                onSelected: (_) => choose(item),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'add',
                    child: Text('Adicionar à playlist'),
                  ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              LayoutBuilder(
                builder: (_, constraints) => Center(
                  child: AstralCover(size: constraints.maxWidth.clamp(0, 360)),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                item?.title ?? '',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (item?.artist != null) Text(item!.artist!),
              StreamBuilder<Duration>(
                stream: audio.player.positionStream,
                initialData: audio.player.position,
                builder: (_, pos) {
                  final end = item?.duration ?? Duration.zero;
                  final at = pos.data ?? Duration.zero;
                  return Column(
                    children: [
                      Slider(
                        value: at.inMilliseconds
                            .clamp(0, end.inMilliseconds)
                            .toDouble(),
                        max: end.inMilliseconds <= 0
                            ? 1
                            : end.inMilliseconds.toDouble(),
                        onChanged: end == Duration.zero
                            ? null
                            : (v) =>
                                  audio.seek(Duration(milliseconds: v.round())),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [Text(time(at)), Text(time(end))],
                      ),
                    ],
                  );
                },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Anterior',
                    icon: const Icon(Icons.skip_previous),
                    onPressed: audio.skipToPrevious,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: PlayButton(audio, filled: true, large: true),
                  ),
                  IconButton(
                    tooltip: 'Próxima',
                    icon: const Icon(Icons.skip_next),
                    onPressed: audio.skipToNext,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
