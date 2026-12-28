<p align="center"><img src="docs/c-portada.svg" width="100%" alt="Vertiz: tu video, en tu equipo"></p>
<p align="center"><a href="#instalar"><b>Instalar</b></a> · <a href="#poderes"><b>Poderes</b></a> · <a href="#preguntas"><b>Preguntas</b></a> · <a href="https://github.com/itlsz/Vertiz/issues"><b>Avisar de un fallo</b></a></p>
<p align="center">Para Windows. Android y macOS van en camino. Versión 0.1, en desarrollo.</p>
<p>Pegas un enlace, eliges la calidad y el archivo queda <b>en tu equipo</b>. Sin páginas llenas de anuncios, sin crear cuentas y sin mandar tu enlace a un servidor de terceros.</p>
<p><img src="docs/h2-01.svg" width="100%" alt="LA HISTORIA"></p><p><img src="docs/c-pasos.svg" width="100%" alt="Pegas, eliges y ya es tuyo"></p>
<p><img src="docs/demo.svg" width="100%" alt="Demostración animada"></p>
<p><sub>Ilustración animada; los pesos son de ejemplo.</sub></p>
<a id="poderes"></a><p><img src="docs/h2-02.svg" width="100%" alt="SUS PODERES"></p><p><img src="docs/c-poderes.svg" width="100%" alt="Video, audio, subtítulos, extras, listas y recorte"></p>
<details><summary><b>La lista completa</b></summary>
<table>
<tr><th>Qué</th><th>Cómo</th></tr>
<tr><td><b>Video</b></td><td>De 144p a 4K, en MP4 o MKV</td></tr>
<tr><td><b>Audio</b></td><td>MP3, M4A, FLAC, Opus y WAV</td></tr>
<tr><td><b>Subtítulos</b></td><td>Español e inglés, aparte o dentro del video</td></tr>
<tr><td><b>Extras</b></td><td>Carátula, capítulos, miniatura y quitar patrocinios</td></tr>
<tr><td><b>Listas</b></td><td>Marcas los videos que quieras</td></tr>
<tr><td><b>Recorte</b></td><td>Solo el tramo que necesitas</td></tr>
<tr><td><b>Antes de bajar</b></td><td>Miniatura, duración y peso de cada calidad</td></tr>
<tr><td><b>Además</b></td><td>Cola, historial, tema claro u oscuro y un manual dentro de la app</td></tr>
</table>
</details>
<p><img src="docs/h2-03.svg" width="100%" alt="LA APP"></p><p><img src="docs/ventana.png" width="100%" alt="La ventana de Vertiz"></p>
<p><img src="docs/h2-04.svg" width="100%" alt="LOS RIVALES"></p><table>
<tr><th></th><th>Vertiz</th><th>Páginas de descarga</th><th>yt-dlp en la consola</th></tr>
<tr><td>Sin anuncios</td><td>Sí</td><td>Casi nunca</td><td>Sí</td></tr>
<tr><td>Sin escribir comandos</td><td>Sí</td><td>Sí</td><td>No</td></tr>
<tr><td>Tu enlace no pasa por un intermediario</td><td>Sí</td><td>No</td><td>Sí</td></tr>
<tr><td>Todas las opciones de yt-dlp</td><td>No</td><td>No</td><td>Sí</td></tr>
</table>
<p>Vertiz usa <a href="https://github.com/yt-dlp/yt-dlp">yt-dlp</a>, que reconoce YouTube, Instagram, TikTok, Facebook, X, Vimeo, SoundCloud y muchos sitios más. Hasta ahora se ha probado con <b>YouTube</b>; si otro sitio te falla, <a href="https://github.com/itlsz/Vertiz/issues">cuéntalo aquí</a>.</p>
<p>No descarga contenido con protección anticopia (Netflix, Spotify y similares) ni cuentas privadas.</p>
<a id="instalar"></a><p><img src="docs/h2-05.svg" width="100%" alt="ARMA TU EQUIPO"></p><p>Todavía no hay instalador, así que se compila en tu equipo. Necesitas <a href="https://docs.flutter.dev/get-started/install/windows">Flutter</a> y las herramientas de C++ de Visual Studio.</p>
<p><b>1.</b> Instala el motor de descarga:</p>
<pre><code>winget install yt-dlp.yt-dlp</code></pre>
<p><b>2.</b> Baja el código y compílalo:</p>
<pre><code>git clone https://github.com/itlsz/Vertiz.git
cd Vertiz
flutter build windows</code></pre>
<p>La app queda en <code>build\windows\x64\runner\Release</code> y tus descargas en <code>Descargas\Vertiz</code>.</p>
<p><img src="docs/h2-06.svg" width="100%" alt="IDENTIDAD SECRETA"></p><ul>
<li>Sin cuentas, sin anuncios y sin estadísticas.</li>
<li>El historial se guarda solo en tu equipo.</li>
<li>La app habla con el sitio del video. Con SponsorBlock solo si lo activas.</li>
</ul>
<a id="preguntas"></a><p><img src="docs/h2-07.svg" width="100%" alt="PREGUNTAS"></p><details><summary><b>¿Es gratis?</b></summary><p>Sí. Es código abierto con licencia MIT.</p></details>
<details><summary><b>Un video no baja. ¿Qué hago?</b></summary><p>Actualiza yt-dlp desde Ajustes. Los sitios cambian a menudo y yt-dlp se adapta rápido.</p></details>
<details><summary><b>¿Para qué sirve FFmpeg?</b></summary><p>Une el video con el audio, convierte a MP3 y recorta.</p></details>
<details><summary><b>¿Habrá versión para iPhone?</b></summary><p>Por ahora no.</p></details>
<p><img src="docs/h2-08.svg" width="100%" alt="DETRÁS DE CÁMARAS"></p><p>Hecho con <a href="https://flutter.dev">Flutter</a>, con un solo código para todas las plataformas.</p>
<table>
<tr><th>Archivo</th><th>Qué hace</th></tr>
<tr><td><a href="lib/downloader.dart"><code>lib/downloader.dart</code></a></td><td>Habla con yt-dlp</td></tr>
<tr><td><a href="lib/app_state.dart"><code>lib/app_state.dart</code></a></td><td>Cola, historial y ajustes</td></tr>
<tr><td><a href="lib/download_page.dart"><code>lib/download_page.dart</code></a></td><td>Pantalla principal</td></tr>
</table>
<p>¿Encontraste un fallo o quieres una función? <a href="https://github.com/itlsz/Vertiz/issues">Abre un aviso</a>. Si te sirve, una estrella ayuda a que otros lo encuentren.</p>
<p><img src="docs/c-final.svg" width="100%" alt="Continuará"></p>
<p>Descarga solo lo que tengas derecho a guardar y respeta las condiciones de cada sitio.</p>
<p align="center">Creado por <a href="https://github.com/itlsz">iTLSZ</a> con <a href="LICENSE">licencia MIT</a>.<br><sub>Vertiz no está afiliado a YouTube ni a ningún otro sitio.</sub></p>
