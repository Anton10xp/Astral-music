import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'connection.dart';
import 'library.dart';
import 'astral_style.dart';

class PlaylistForm extends StatefulWidget {
  final Library library;
  final Widget? bottomBar;
  const PlaylistForm(this.library, {super.key, this.bottomBar});
  @override
  State<PlaylistForm> createState() => _PlaylistFormState();
}

class _PlaylistFormState extends State<PlaylistForm> {
  final name = TextEditingController();
  File? photo;
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
      );
      if (mounted && picked != null) setState(() => photo = File(picked.path));
    } catch (_) {
      if (mounted) setState(() => error = 'Não foi possível abrir a foto.');
    }
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Escolha um nome.');
      return;
    }
    setState(() => saving = true);
    try {
      final created = await widget.library.createPlaylist(name.text, photo);
      if (mounted) Navigator.pop(context, created);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Não foi possível salvar a playlist.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AstralScaffold(
    appBar: AppBar(title: const Text('Criar playlist')),
    bottomNavigationBar: widget.bottomBar,
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: InkWell(
            onTap: choose,
            borderRadius: BorderRadius.circular(28),
            child: AstralCover(
              file: photo,
              size: 168,
              icon: Icons.add_photo_alternate_outlined,
            ),
          ),
        ),
        TextButton(
          onPressed: choose,
          child: Text(photo == null ? 'Escolher foto de capa' : 'Trocar foto'),
        ),
        TextField(
          controller: name,
          maxLength: 100,
          decoration: const InputDecoration(labelText: 'Nome da playlist'),
        ),
        const SizedBox(height: 12),
        if (error != null) Text(error!),
        FilledButton(
          onPressed: saving ? null : save,
          child: const Text('Criar playlist'),
        ),
      ],
    ),
  );
}

class ConnectionForm extends StatefulWidget {
  final Connection? current;
  final Future<void> Function(Connection) connect;
  final Widget? bottomBar;
  const ConnectionForm(this.current, this.connect, {super.key, this.bottomBar});
  @override
  State<ConnectionForm> createState() => _ConnectionFormState();
}

class _ConnectionFormState extends State<ConnectionForm> {
  late final url = TextEditingController(text: widget.current?.base.toString());
  late final token = TextEditingController(text: widget.current?.token);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    url.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.connect(Connection(url.text, token.text));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is FormatException
              ? e.message
              : 'Confira o endereço, o código de acesso e sua conexão.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AstralScaffold(
    appBar: AppBar(title: const Text('Conectar biblioteca')),
    bottomNavigationBar: widget.bottomBar,
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 12, bottom: 28),
          child: Center(child: AstralCover(size: 104)),
        ),
        TextField(
          controller: url,
          autocorrect: false,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Endereço HTTPS do serviço',
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: token,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Código de acesso'),
        ),
        const SizedBox(height: 20),
        if (error != null) Text(error!),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Conectando…' : 'Conectar'),
        ),
      ],
    ),
  );
}
