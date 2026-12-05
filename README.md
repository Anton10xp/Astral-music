# Astral music

[Baixar o APK para Android](https://github.com/Anton10xp/Astral-music/releases/download/v0.2.0/astral-music.apk)

No celular com Android 7.0 ou posterior, baixe o APK, abra o arquivo e toque em **Instalar**. Se o Android pedir, permita a instalação pelo navegador ou gerenciador de arquivos que abriu o APK.

Para experimentar, abra o app e toque em **Testar sem conta**. A demonstração tem duas faixas instrumentais geradas no celular e funciona em modo avião. Ela faz zero requisições à Cloudflare e guarda suas playlists de teste separadamente. Para conectar uma biblioteca própria, use o ícone da nuvem.

Astral music é um app Android para ouvir minha biblioteca pessoal de músicas. Dá para buscar faixas, criar playlists com capas escolhidas no celular e baixar músicas para ouvir sem internet. O player tem controles na barra inferior e continua tocando com a tela bloqueada.

Sou estudante de inteligência artificial e comecei este projeto para resolver uma necessidade minha, ouvir minhas músicas no celular onde eu estiver. Usei agentes de IA durante o desenvolvimento para explorar ideias, implementar recursos e escrever testes. Validei o app no meu POCO X7 Pro.

O app foi feito em Flutter. Um Cloudflare Worker entrega o catálogo e o áudio de um bucket privado do R2. O celular guarda os downloads, as playlists e o histórico de reprodução.

## Telas do app

Capturas da interface com faixas e playlists fictícias.

<p>
  <img src="docs/screenshots/inicio.png" width="220" alt="Tela Início com histórico, playlists e controles de reprodução">
  <img src="docs/screenshots/busca.png" width="220" alt="Tela Busca com faixas e botões para baixar">
  <img src="docs/screenshots/biblioteca.png" width="220" alt="Tela Minha biblioteca com playlists e músicas baixadas">
</p>

## Rodar o app pelo código

Com o Flutter e o Android SDK configurados, execute a partir da raiz do repositório.

```sh
cd app
flutter pub get
flutter analyze
flutter test
flutter run
```

Para gerar um APK de teste, execute `flutter build apk --debug` na pasta `app`. O APK fica em `app/build/app/outputs/flutter-apk/app-debug.apk`.

## Conectar sua biblioteca

Use um bucket R2 privado com arquivos de áudio que você tem permissão de usar. Em `worker/wrangler.jsonc`, aponte `bucket_name` para o seu bucket. Preencha `worker/src/catalog.mjs` com um ID único, o nome exato do objeto no R2, o título, o artista e o tamanho em bytes de cada MP3.

Com o Wrangler autenticado na sua conta Cloudflare, publique o Worker e configure o segredo `DEVICE_TOKEN`. O segundo comando pede o código sem gravá-lo no repositório.

```sh
cd worker
npx wrangler deploy
npx wrangler secret put DEVICE_TOKEN
```

No app, toque no ícone da nuvem e informe o endereço HTTPS do seu Worker e o mesmo código de acesso. O repositório traz um catálogo inicial vazio para você montar sua própria biblioteca.

Para executar os testes do serviço a partir da raiz, use `node --test worker/test/service.test.mjs`.
