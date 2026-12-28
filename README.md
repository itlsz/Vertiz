# Vertiz

Video y audio, en tu equipo. Pega un enlace y descarga, sin servidores.

Versión 0.1. Usa [yt-dlp](https://github.com/yt-dlp/yt-dlp) y [FFmpeg](https://ffmpeg.org).

| Sistema | Estado |
|---|---|
| Windows | Funciona |
| macOS | En desarrollo, sin probar |
| Android | Pendiente |

## Requisitos

En Windows, este comando instala también FFmpeg y Deno, que yt-dlp necesita:

```powershell
winget install yt-dlp.yt-dlp
```

En Mac:

```bash
brew install yt-dlp ffmpeg deno
```

Los archivos quedan en la carpeta `Vertiz` dentro de Descargas.

## Compilar

Con [Flutter](https://docs.flutter.dev/get-started). Windows necesita las herramientas de C++ de Visual Studio; macOS se compila en un Mac con Xcode.

```powershell
flutter test
```

```powershell
flutter build windows
```

## Funciones

- Varios enlaces en cola, historial y ajustes.
- Vista previa con miniatura, calidades disponibles y peso aproximado.
- Listas de reproducción, eligiendo qué videos bajar.
- Recorte de un tramo.

## Uso responsable

Descarga solo contenido tuyo o que tengas permiso de guardar, y respeta las condiciones de cada sitio.
