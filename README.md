<p><picture><source media="(max-width: 600px)" srcset="docs/n4-mosaico-m.svg"><img src="docs/n4-mosaico.svg" width="100%" alt="Vertiz: video y audio en tu equipo; hasta 4K, MP3 y FLAC, sin anuncios, TikTok sin marca"></picture></p>
<p align="center"><sub>Windows · Android · macOS<br>Android y macOS en pruebas · versión 0.1</sub></p>
<a href="#instalar"><picture><source media="(max-width: 600px)" srcset="docs/n4-instalar-m.svg"><img src="docs/n4-instalar.svg" width="100%" alt="Instalar Vertiz"></picture></a>
<p><img src="docs/ventana.png" width="100%" alt="La ventana de Vertiz"></p>
<h2>De dónde puedes descargar</h2>
<table>
<tr><th>Sitio</th><th>Qué puedes bajar</th></tr>
<tr><td><b>YouTube</b></td><td>Video de 144p a 4K o solo audio; listas y recortes</td></tr>
<tr><td><b>TikTok</b></td><td>Video sin marca de agua o solo audio</td></tr>
<tr><td><b>Instagram</b></td><td>Reels y publicaciones con video</td></tr>
<tr><td><b>Facebook</b></td><td>Videos y reels</td></tr>
<tr><td><b>X (Twitter)</b></td><td>Publicaciones con video</td></tr>
<tr><td><b>Reddit</b></td><td>Publicaciones con video</td></tr>
<tr><td><b>Dailymotion</b></td><td>Video o solo audio</td></tr>
<tr><td><b>SoundCloud</b></td><td>Audio con carátula y datos</td></tr>
</table>
<p><b>También:</b> Pinterest · LinkedIn · Tumblr</p>
<p><b>Directos y clips:</b> Twitch · Kick · Rumble · Streamable</p>
<p><b>Plataformas de video:</b> Vimeo · Dailymotion · Bilibili · TED · Internet Archive</p>
<p><b>Música y audio:</b> YouTube Music · SoundCloud · Bandcamp · Mixcloud</p>
<p>Y más de mil sitios que reconoce <a href="https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md">yt-dlp: lista completa</a>.</p>
<p><sub>Probados con Vertiz: YouTube y TikTok. Algunos contenidos piden tu sesión (cajón Red). No se descarga lo protegido contra copia, como Netflix, Disney+ o Spotify.</sub></p>
<a id="instalar"></a>
<details><summary><b>Instalar</b></summary>
<p><b>Windows</b></p>
<pre><code>winget install yt-dlp.yt-dlp
git clone https://github.com/itlsz/Vertiz.git
cd Vertiz
flutter build windows</code></pre>
<p><b>Android</b> (en pruebas): el motor va dentro de la app.</p>
<p>Baja <code>Vertiz-android</code> desde <a href="https://github.com/itlsz/Vertiz/actions/workflows/android.yml">Actions</a> o compílalo:</p>
<pre><code>flutter build apk --release --split-per-abi</code></pre>
<p><b>macOS</b> (en pruebas): baja <code>Vertiz-mac</code> desde <a href="https://github.com/itlsz/Vertiz/actions/workflows/macos.yml">Actions</a> (pide iniciar sesión en GitHub) e instala el motor:</p>
<pre><code>brew install yt-dlp ffmpeg deno</code></pre>
</details>
<details><summary><b>Todo lo que hace</b></summary>
<ul>
<li><b>Video</b> de 144p a 4K, en MP4 o MKV</li>
<li><b>Audio</b> en MP3, M4A, FLAC, Opus o WAV</li>
<li><b>Subtítulos</b> en español e inglés</li>
<li><b>Carátula, capítulos</b> y sin patrocinios</li>
<li><b>Listas y recortes</b> por tiempo</li>
<li><b>Red</b>: proxy, velocidad y tu sesión del navegador</li>
<li><b>Modo experto</b> para escribir otras opciones de yt-dlp</li>
</ul>
</details>
<details><summary><b>Privacidad</b></summary>
<p>Sin cuentas, sin anuncios y sin estadísticas. El historial se queda en tu equipo.</p>
</details>
<p>Descarga solo lo que tengas derecho a guardar.</p>
<p align="center">Creado por <a href="https://github.com/itlsz">iTLSZ</a> · <a href="LICENSE">licencia MIT</a><br><sub>No afiliado a YouTube ni a otros sitios.</sub></p>
