import 'package:material_ui/material_ui.dart';

import 'board.dart';
import 'pages.dart';
import 'ticket.dart';

/// Lo que Vertiz puede descargar, y lo que todavía no.
class ManualPage extends StatelessWidget {
  const ManualPage({super.key});

  static const _chapters = [
    (
      'DE DÓNDE',
      [
        (
          'Sitios conocidos',
          'YouTube, Instagram, TikTok, Facebook, X, Vimeo, SoundCloud, Twitch, '
              'Reddit y Dailymotion.'
        ),
        (
          'Muchos más',
          'El motor, yt-dlp, reconoce más de mil sitios. Si uno cambia, puede '
              'fallar hasta que actualices el motor en Ajustes.'
        ),
        (
          'Contenido privado',
          'Lo que tu cuenta pueda ver. La sesión de Instagram se pone en '
              'Ajustes; en Windows y Mac, el cajón Red sirve para otros sitios.'
        ),
      ]
    ),
    (
      'FOTOS Y SPOTIFY',
      [
        (
          'Fotos',
          'La pestaña Fotos baja fotos y carruseles de TikTok, Instagram y '
              'otros sitios. En Android, la primera vez baja su motor.'
        ),
        (
          'Instagram',
          'Las historias, y a veces otras publicaciones, piden tu sesión. En '
              'Ajustes pulsa Entrar en Instagram: Vertiz no ve tu contraseña y '
              'puedes cerrar la sesión cuando quieras. Instagram puede limitar '
              'las cuentas que descargan mucho.'
        ),
        (
          'Archivo de cookies',
          'Si tu navegador no deja leer la sesión, exporta un cookies.txt con '
              'una extensión y elígelo con "Archivo…". Ese archivo abre tu '
              'cuenta: no lo compartas y bórralo al terminar.'
        ),
        (
          'Spotify',
          'Su audio está protegido. Vertiz lee el título y el artista, busca la '
              'canción en YouTube y la guarda con esos datos: puede salir otra '
              'versión. Solo canciones sueltas.'
        ),
      ]
    ),
    (
      'SEGUNDO PLANO',
      [
        (
          'Android',
          'Puedes salir de la app: una notificación muestra el avance y deja '
              'cancelar. Permite las notificaciones cuando lo pida.'
        ),
        (
          'Windows y Mac',
          'Deja la app abierta, aunque sea minimizada. Al terminar te avisa el '
              'sistema.'
        ),
      ]
    ),
    (
      'VIDEO',
      [
        ('Formato', 'Archivo MP4 con su sonido.'),
        (
          'Calidades',
          '144p, 240p, 360p, 480p, 720p, 1080p, 2K y 4K. Solo aparecen las que '
              'tenga cada enlace.'
        ),
        ('Mejor', 'La mayor que ofrezca el enlace; el boleto dice cuál es.'),
        (
          '4K en Mac',
          'QuickTime no abre algunos videos en 2K o 4K. Usa VLC, o elige 1080p.'
        ),
        (
          'Peso',
          'Es aproximado. Un guion significa que el sitio no lo informa.'
        ),
      ]
    ),
    (
      'AUDIO',
      [
        ('MP3', 'Se abre en casi cualquier aparato.'),
        ('M4A', 'Buena calidad con archivos pequeños.'),
        ('FLAC y WAV', 'Archivos grandes, sin pérdida al convertir.'),
        ('Opus', 'Pesa poco y suena bien.'),
        ('MP3 a 320', 'En el cajón Formato. No mejora un audio de origen pobre.'),
        ('Datos', 'Guarda título y autor dentro del archivo, si se conocen.'),
      ]
    ),
    (
      'CAJONES',
      [
        (
          'Subtítulos',
          'En español e inglés, en archivo SRT o dentro del video. Los '
              'automáticos pueden tener errores.'
        ),
        (
          'Extras',
          'Carátula, capítulos, separar por capítulos, guardar la miniatura '
              'y quitar patrocinios (solo YouTube).'
        ),
        ('Formato', 'Video en MKV o MP3 a 320 kbps.'),
        (
          'Archivo',
          'Guardar la descripción y los datos del video, o usar nombres sin '
              'espacios ni acentos.'
        ),
        (
          'Red',
          'Proxy, velocidad máxima y, en el computador, usar la sesión que ya '
              'tienes en tu navegador. Chrome y Edge a veces no lo permiten en '
              'Windows; Firefox suele funcionar.'
        ),
        (
          'Experto',
          'Escribe cualquier otra opción de yt-dlp. No se admiten las que '
              'ejecutan otros programas, como --exec.'
        ),
      ]
    ),
    (
      'CÓMO PEDIRLO',
      [
        (
          'Enlace copiado',
          'Si copiaste un enlace, Vertiz te lo ofrece al abrirla. En Windows y '
              'Mac también puedes arrastrarlo a la ventana.'
        ),
        (
          'Varios enlaces',
          'Pégalos juntos. Bajan dos a la vez; en Ajustes puedes elegir de una '
              'a tres.'
        ),
        (
          'Lista completa',
          'Muestra todos los videos de una lista para marcar los que quieras.'
        ),
        (
          'Recortar',
          'Baja solo un tramo. Escribe el tiempo como 1:20 o 1:02:03. Tarda '
              'un poco más.'
        ),
        (
          'Carpeta',
          'Los archivos quedan en Descargas, dentro de Vertiz. Se cambia en '
              'Ajustes.'
        ),
      ]
    ),
    (
      'ACTUALIZAR',
      [
        (
          'Vertiz',
          'Si hay una versión nueva, Ajustes muestra un punto rojo. Pulsa '
              'Actualizar: en Windows y Mac se cierra y se abre ya nueva; en '
              'Android confirmas la instalación.'
        ),
        ('Motor', 'También en Ajustes. Hazlo si un sitio deja de funcionar.'),
      ]
    ),
    (
      'LO QUE NO HACE',
      [
        (
          'Contenido protegido',
          'Netflix, Disney+, Prime Video, Spotify y otros con protección '
              'anticopia.'
        ),
      ]
    ),
  ];

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'Manual',
        child: ListView(
          children: [
            for (final (chapter, entries) in _chapters)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Material(
                  color: ivory,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(chapter,
                            style: const TextStyle(
                                color: ink,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        for (final (name, text) in entries) ...[
                          const Divider(color: Color(0x441C1710)),
                          Text(name,
                              style: const TextStyle(
                                  color: ink, fontWeight: FontWeight.bold)),
                          Text(text, style: const TextStyle(color: ink)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            const Text(
                'Descarga solo contenido tuyo o que tengas permiso de guardar.'),
          ],
        ),
      );
}
