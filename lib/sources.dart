/// Lo que no baja yt-dlp solo: canciones de Spotify y fotos.
library;

import 'dart:convert';
import 'dart:io';

class Song {
  const Song(this.title, this.artist, [this.cover]);
  final String title;
  final String artist;
  final String? cover;

  /// Lo que se le pide a yt-dlp: la primera coincidencia en YouTube.
  String get search => 'ytsearch1:$artist $title';
}

bool isSpotify(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return host == 'open.spotify.com' || host == 'spotify.link';
}

/// Enlaces que son de fotos sin duda: fotos de TikTok y stories.
bool looksLikePhotos(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  return (uri.host.toLowerCase().endsWith('tiktok.com') &&
          uri.path.contains('/photo/')) ||
      needsSession(url);
}

bool isInstagram(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  return host == 'instagram.com' || host.endsWith('.instagram.com');
}

/// Historias y destacadas; "/s/" es como las comparte Instagram.
bool needsSession(String url) =>
    isInstagram(url) &&
    RegExp('^/(stories|s)/').hasMatch(Uri.parse(url).path);

/// Enlaces que son una lista o un canal entero, no un video. Sin esto, yt-dlp
/// los bajaría completos aunque nadie lo haya pedido.
bool looksLikeList(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return false;
  final host = uri.host.toLowerCase();
  if (host == 'youtube.com' || host.endsWith('.youtube.com')) {
    // Un canal sí puede tener debajo un video: su directo.
    return RegExp(r'^/(playlist$|@|channel/|c/|user/)').hasMatch(uri.path) &&
        !uri.path.endsWith('/live');
  }
  // Un perfil: instagram.com/usuario o tiktok.com/@usuario.
  if (isInstagram(url) || host.endsWith('tiktok.com')) {
    return RegExp(isInstagram(url) ? r'^/[^/]+/?$' : r'^/@[^/]+/?$')
        .hasMatch(uri.path);
  }
  return (host == 'soundcloud.com' || host.endsWith('.soundcloud.com')) &&
      uri.path.contains('/sets/');
}

String _unescape(String text) => text.replaceAllMapped(
        RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|quot|apos|lt|gt);'), (m) {
      final name = m[1]!;
      if (name.startsWith('#x')) {
        return String.fromCharCode(int.parse(name.substring(2), radix: 16));
      }
      if (name.startsWith('#')) {
        return String.fromCharCode(int.parse(name.substring(1)));
      }
      return const {
        'amp': '&',
        'quot': '"',
        'apos': "'",
        'lt': '<',
        'gt': '>',
      }[name]!;
    });

/// Lee título, artista y carátula de la página de una canción. Null si la
/// página no es de una canción.
Song? parseSpotify(String html) {
  String? meta(String name) {
    final match =
        RegExp('<meta (?:property|name)="$name" content="([^"]*)"')
            .firstMatch(html);
    return match == null ? null : _unescape(match[1]!);
  }

  final title = meta('og:title');
  // "Artista · Álbum · Song · Año"
  final artist = meta('music:musician_description') ??
      meta('og:description')?.split(' · ').first;
  final isSong = html.contains('content="music.song"') ||
      meta('music:musician_description') != null;
  if (title == null || artist == null || !isSong) return null;
  return Song(title, artist, meta('og:image'));
}

/// Consulta la página pública de la canción. No se toca el audio de Spotify.
Future<Song?> fetchSpotify(String url) async {
  final client = HttpClient()
    ..userAgent = 'Vertiz'
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final html = await response
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    return parseSpotify(html);
  } finally {
    client.close();
  }
}
