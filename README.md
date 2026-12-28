<p align="center"><img src="docs/portada.svg" width="100%" alt="Vertiz. Video y audio, en tu equipo."></p>

<p align="center">Para Windows. Android y macOS van en camino.<br>Versión 0.1, en desarrollo.</p>

Pegas un enlace, eliges la calidad y el archivo queda **en tu equipo**. Sin páginas llenas de anuncios, sin crear cuentas y sin mandar tu enlace a un servidor de terceros.

<p align="center"><img src="docs/pasos.svg" width="100%" alt="Pega el enlace, elige la calidad y descarga."></p>

<img src="docs/ventana.png" width="100%" alt="La ventana de Vertiz: el enlace en un boleto, la vista del video a la izquierda y las calidades a la derecha.">

## Lo que puedes hacer

- **Ver antes de bajar:** miniatura, duración y el peso aproximado de cada calidad.
- **Video de 144p a 4K**, en MP4 o MKV. Solo aparecen las calidades que tenga el enlace.
- **Solo el audio:** MP3, M4A, FLAC, Opus o WAV.
- **Subtítulos** en español e inglés, en archivo aparte o dentro del video.
- **Extras:** carátula, capítulos, miniatura y quitar patrocinios en YouTube.
- **Listas completas**, marcando los videos que quieras.
- **Recortar** y bajar solo un tramo.
- **Cola e historial**, con tema claro u oscuro.

## De dónde descarga

Vertiz usa [yt-dlp](https://github.com/yt-dlp/yt-dlp), que reconoce YouTube, Instagram, TikTok, Facebook, X, Vimeo, SoundCloud y muchos sitios más. Hasta ahora se ha probado con **YouTube**; si otro sitio te falla, [cuéntalo aquí](https://github.com/itlsz/Vertiz/issues).

No descarga contenido con protección anticopia (Netflix, Spotify y similares) ni cuentas privadas.

## Instalar

Todavía no hay instalador: por ahora se compila desde el código.

1. Instala yt-dlp. En Windows, este comando trae también FFmpeg y Deno, que necesita:

   ```powershell
   winget install yt-dlp.yt-dlp
   ```

2. Instala [Flutter](https://docs.flutter.dev/get-started) y las herramientas de C++ de Visual Studio.
3. Descarga y compila:

   ```powershell
   git clone https://github.com/itlsz/Vertiz.git
   ```

   ```powershell
   cd Vertiz
   ```

   ```powershell
   flutter build windows
   ```

La app queda en `build\windows\x64\runner\Release`. Tus descargas van a la carpeta `Vertiz`, dentro de Descargas.

## Tu privacidad

Vertiz no tiene cuentas, anuncios ni estadísticas. El historial se guarda solo en tu equipo. La app se conecta al sitio del enlace para leerlo y bajarlo y, si activas «Quitar patrocinios», yt-dlp consulta el servicio [SponsorBlock](https://sponsor.ajay.app).

## Lo que viene

- [ ] Instalador para Windows
- [ ] Android, con «Compartir → Vertiz»
- [ ] macOS
- [ ] Fotos y carruseles

## Preguntas

<details>
<summary><strong>Una descarga falló</strong></summary>
<br>

Los sitios cambian a menudo. En **Ajustes**, pulsa **Actualizar yt-dlp** y vuelve a intentarlo.
</details>

<details>
<summary><strong>¿Por qué un video no muestra el peso?</strong></summary>
<br>

Algunos sitios no lo informan. La descarga funciona igual.
</details>

## El código

Hecho con Flutter. Las pantallas y los dibujos son propios.

- [`lib/downloader.dart`](lib/downloader.dart): el motor, que habla con yt-dlp.
- [`lib/app_state.dart`](lib/app_state.dart): la cola, el historial y los ajustes.
- [`lib/download_page.dart`](lib/download_page.dart): la pantalla principal.
- [`test`](test): se comprueban con `flutter test`.

## Uso responsable

Descarga solo contenido tuyo o que tengas permiso de guardar, y respeta las condiciones de cada sitio.

<br>

<p align="center">Creado por <a href="https://github.com/itlsz">iTLSZ</a>.<br>
<sub>Vertiz no está afiliado a YouTube, Instagram, TikTok ni a ningún otro sitio.</sub></p>
