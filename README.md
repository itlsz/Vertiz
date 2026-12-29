<p><picture><source media="(max-width: 600px)" srcset="docs/n4-mosaico-m.svg"><img src="docs/n4-mosaico.svg" width="100%" alt="Vertiz: video y audio en tu equipo; hasta 4K, MP3 y FLAC, sin anuncios, TikTok sin marca de agua"></picture></p>
<p align="center"><a href="https://github.com/itlsz/Vertiz/releases/latest/download/Vertiz-windows.zip"><img src="docs/n4-windows.svg" width="32%" alt="Descargar para Windows"></a>
<a href="https://github.com/itlsz/Vertiz/releases/latest/download/Vertiz-android.apk"><img src="docs/n4-android.svg" width="32%" alt="Descargar para Android"></a>
<a href="https://github.com/itlsz/Vertiz/releases/latest/download/Vertiz-mac.zip"><img src="docs/n4-mac.svg" width="32%" alt="Descargar para Mac"></a></p>
<p align="center"><sub>Versión 0.4.0 para Windows, Android y Mac · <a href="https://github.com/itlsz/Vertiz/releases">todas las versiones</a></sub></p>
<p><img src="docs/ventana.webp" width="100%" alt="La ventana de Vertiz con un video listo para descargar"></p>
<p><picture><source media="(max-width: 600px)" srcset="docs/enlace-m.webp"><img src="docs/enlace.webp" width="100%" alt="Pega el enlace. De YouTube, TikTok, Instagram, Facebook, X, Reddit, SoundCloud, Spotify y más de mil sitios."></picture></p>
<p><picture><source media="(max-width: 600px)" srcset="docs/calidad-m.webp"><img src="docs/calidad.webp" width="100%" alt="Elige cómo lo quieres. De 144p a 4K, con el peso a la vista. O solo el audio: MP3, M4A, FLAC, Opus y WAV."></picture></p>
<p><picture><source media="(max-width: 600px)" srcset="docs/opciones-m.webp"><img src="docs/opciones.webp" width="100%" alt="Quédate solo con lo tuyo. Recorta un tramo, marca videos de una lista o añade subtítulos, carátula y capítulos."></picture></p>
<p><picture><source media="(max-width: 600px)" srcset="docs/instalar-m.webp"><img src="docs/instalar.webp" width="100%" alt="Instálalo. Windows: baja el zip, abre Vertiz.exe y pulsa Instalar. Android: baja el APK, ábrelo y comparte un enlace con Vertiz. Mac: baja el zip, abre Vertiz y pulsa Instalar."></picture></p>

En Windows y Mac, al abrir Vertiz pulsa «Instalar» y él mismo instala el motor. En Android ya va dentro.

Pega varios enlaces y bajan a la vez, usa el que acabas de copiar o, en Windows y Mac, arrástralo a la ventana.

<details>
<summary><b>Dudas al instalar</b></summary>

- **El motor a mano:** en Windows, `winget install yt-dlp.yt-dlp` y `winget install mikf.gallery-dl`. En Mac, con [Homebrew](https://brew.sh), `brew install yt-dlp ffmpeg deno gallery-dl`.
- **Android:** es para teléfonos de 64 bits. Permite instalar apps desconocidas cuando lo pida. La primera descarga tarda más.
- **Mac:** si macOS frena la app, ve a Ajustes del Sistema, Privacidad y seguridad, y pulsa «Abrir igualmente».
- **Actualizar:** un punto rojo en Ajustes avisa cuando hay algo nuevo, de Vertiz o del motor, y ahí mismo lo actualizas. Desde la 0.4.0 o una anterior, baja la nueva a mano una última vez. En Android, si tienes una versión anterior a la 0.4.0, desinstálala primero.

</details>

<details>
<summary><b>Fotos, historias y Spotify</b></summary>

- **Fotos y carruseles:** en los tres sistemas. En Android, la primera vez baja el motor de fotos.
- **Instagram:** las historias y las cuentas privadas que sigues piden tu sesión. En Ajustes pulsas «Entrar en Instagram» y entras desde la propia app. La sesión se queda en tu equipo y Vertiz nunca ve tu contraseña.
- **Spotify:** no se toma su audio. Vertiz lee el título y el artista y busca la canción en YouTube, así que puede salir otra versión.
- **Sitios para adultos (+18):** el motor reconoce varios, sin probar en Vertiz.

</details>

<details>
<summary><b>Compilar el código</b></summary>

Con [Flutter](https://flutter.dev) instalado:

```
git clone https://github.com/itlsz/Vertiz.git
cd Vertiz
flutter build windows   # o apk, o macos
```

</details>

<p align="center">Sin cuentas, sin anuncios y sin estadísticas. Descarga solo lo que tengas derecho a guardar.</p>
<p align="center">Creado por <a href="https://github.com/itlsz">iTLSZ</a> · <a href="https://github.com/itlsz/Vertiz/issues">fallos e ideas</a> · <a href="LICENSE">licencia MIT</a> · <a href="android/LICENCIA.md">Android: GPL-3.0</a><br><sub>No afiliado a YouTube ni a otros sitios. En las imágenes: Big Buck Bunny, © Blender Foundation, CC BY 3.0.</sub></p>
