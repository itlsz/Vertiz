<p align="center"><img src="docs/portada.svg" width="100%" alt="Vertiz. Video y audio, en tu equipo."></p>
<p align="center"><a href="#instalar"><img src="docs/b-instalar.svg" width="220" alt="INSTALAR"></a> <a href="#como"><img src="docs/b-como.svg" width="220" alt="CÓMO FUNCIONA"></a> <a href="https://github.com/itlsz/Vertiz/issues"><img src="docs/b-fallo.svg" width="220" alt="AVISAR UN FALLO"></a></p>
<p align="center">Para Windows. Android y macOS van en camino. Versión 0.1, en desarrollo.</p>
<p>Pegas un enlace, eliges la calidad y el archivo queda <b>en tu equipo</b>. Sin páginas llenas de anuncios, sin crear cuentas y sin mandar tu enlace a un servidor de terceros.</p>
<p><img src="docs/pasos.svg" width="100%" alt="Pega el enlace, elige la calidad y descarga."></p>
<a id="como"></a><p><img src="docs/h1-como.svg" width="100%" alt="Así funciona"></p><p><img src="docs/demo.svg" width="100%" alt="Demostración animada"></p>
<p><sub>Ilustración animada; los pesos son de ejemplo.</sub></p>
<p><img src="docs/h1-hace.svg" width="100%" alt="Lo que hace"></p><p><img src="docs/funciones.svg" width="100%" alt="Video, audio, subtítulos, extras, listas y recorte"></p>
<p><img src="docs/h1-app.svg" width="100%" alt="La app"></p><p><img src="docs/ventana.png" width="100%" alt="La ventana de Vertiz"></p>
<p><img src="docs/h1-otra.svg" width="100%" alt="Comparación"></p><table>
<tr><th></th><th>Vertiz</th><th>Páginas de descarga</th><th>yt-dlp en la consola</th></tr>
<tr><td>Sin anuncios</td><td>Sí</td><td>Casi nunca</td><td>Sí</td></tr>
<tr><td>Sin escribir comandos</td><td>Sí</td><td>Sí</td><td>No</td></tr>
<tr><td>Tu enlace no pasa por un intermediario</td><td>Sí</td><td>No</td><td>Sí</td></tr>
<tr><td>Todas las opciones de yt-dlp</td><td>Con el modo experto</td><td>No</td><td>Sí</td></tr>
</table>
<p><img src="docs/h1-sitios.svg" width="100%" alt="De dónde baja"></p><p>Vertiz usa <a href="https://github.com/yt-dlp/yt-dlp">yt-dlp</a>, que reconoce YouTube, Instagram, TikTok, Facebook, X, Vimeo, SoundCloud y muchos sitios más. Hasta ahora se ha probado con <b>YouTube</b>; si otro sitio te falla, <a href="https://github.com/itlsz/Vertiz/issues">cuéntalo aquí</a>.</p>
<p>No descarga contenido con protección anticopia (Netflix, Spotify y similares) ni cuentas privadas.</p>
<a id="instalar"></a><p><img src="docs/h1-instalar.svg" width="100%" alt="Instalar"></p><p>Todavía no hay instalador, así que se compila en tu equipo. Necesitas <a href="https://docs.flutter.dev/get-started/install/windows">Flutter</a> y las herramientas de C++ de Visual Studio.</p>
<p><b>1.</b> Instala el motor de descarga:</p>
<pre><code>winget install yt-dlp.yt-dlp</code></pre>
<p><b>2.</b> Baja el código y compílalo:</p>
<pre><code>git clone https://github.com/itlsz/Vertiz.git
cd Vertiz
flutter build windows</code></pre>
<p>La app queda en <code>build\windows\x64\runner\Release</code> y tus descargas en <code>Descargas\Vertiz</code>.</p>
<p><img src="docs/h1-priv.svg" width="100%" alt="Privacidad"></p><ul>
<li>Sin cuentas, sin anuncios y sin estadísticas.</li>
<li>El historial se guarda solo en tu equipo.</li>
<li>La app habla con el sitio del video. Con SponsorBlock solo si lo activas.</li>
</ul>
<p><img src="docs/h1-viene.svg" width="100%" alt="Lo que viene"></p><table>
<tr><th>Paso</th><th>Estado</th></tr>
<tr><td>Windows: video, audio y opciones</td><td>Listo</td></tr>
<tr><td>Instalador para Windows</td><td>Pendiente</td></tr>
<tr><td>Android, con Compartir a Vertiz</td><td>Pendiente</td></tr>
<tr><td>macOS</td><td>Pendiente</td></tr>
<tr><td>Fotos y carruseles</td><td>Pendiente</td></tr>
</table>
<p><img src="docs/h1-preg.svg" width="100%" alt="Preguntas"></p><details><summary><b>¿Es gratis?</b></summary><p>Sí. Es código abierto con licencia MIT.</p></details>
<details><summary><b>Un video no baja. ¿Qué hago?</b></summary><p>Actualiza yt-dlp desde Ajustes. Los sitios cambian a menudo y yt-dlp se adapta rápido.</p></details>
<details><summary><b>¿Para qué sirve FFmpeg?</b></summary><p>Une el video con el audio, convierte a MP3 y recorta.</p></details>
<details><summary><b>¿Habrá versión para iPhone?</b></summary><p>Por ahora no.</p></details>
<p><img src="docs/h1-codigo.svg" width="100%" alt="El código"></p><p>Hecho con <a href="https://flutter.dev">Flutter</a>, con un solo código para todas las plataformas.</p>
<table>
<tr><th>Archivo</th><th>Qué hace</th></tr>
<tr><td><a href="lib/downloader.dart"><code>lib/downloader.dart</code></a></td><td>Habla con yt-dlp</td></tr>
<tr><td><a href="lib/app_state.dart"><code>lib/app_state.dart</code></a></td><td>Cola, historial y ajustes</td></tr>
<tr><td><a href="lib/download_page.dart"><code>lib/download_page.dart</code></a></td><td>Pantalla principal</td></tr>
</table>
<p>¿Encontraste un fallo o quieres una función? <a href="https://github.com/itlsz/Vertiz/issues">Abre un aviso</a>. Si te sirve, una estrella ayuda a que otros lo encuentren.</p>
<hr>
<p>Descarga solo lo que tengas derecho a guardar y respeta las condiciones de cada sitio.</p>
<p align="center">Creado por <a href="https://github.com/itlsz">iTLSZ</a> con <a href="LICENSE">licencia MIT</a>.<br><sub>Vertiz no está afiliado a YouTube ni a ningún otro sitio.</sub></p>
