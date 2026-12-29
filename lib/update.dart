/// El aviso de versión nueva: qué versión es esta y cuál es la última.
library;

import 'dart:convert';
import 'dart:io';

import 'android.dart';

/// La misma de pubspec.yaml; una prueba comprueba que coincidan.
const appVersion = '0.4.0';

const _repo = 'itlsz/Vertiz';
const releasesPage = 'https://github.com/$_repo/releases/latest';

List<int>? _numbers(String version) {
  final match = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch(version.trim());
  return match == null
      ? null
      : [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
}

/// Si [candidate] es posterior a [current]. Lo que no se entiende no lo es.
bool isNewer(String candidate, [String current = appVersion]) {
  final a = _numbers(candidate), b = _numbers(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// La última versión publicada de Vertiz, como "0.4.0".
Future<String?> fetchLatest() async =>
    (await fetchTag(_repo))?.replaceFirst('v', '');

/// La etiqueta de la última versión de [repo]. Null si no se pudo saber.
Future<String?> fetchTag(String repo) async =>
    (await fetchRelease(repo))?['tag_name'] as String?;

/// La última publicación de [repo]. Null si no se pudo saber.
/// Solo se lee la página pública de GitHub: no se envía nada de la persona.
Future<Map<String, dynamic>?> fetchRelease([String repo = _repo]) async {
  final client = HttpClient()
    ..userAgent = 'Vertiz'
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client
        .getUrl(Uri.https('api.github.com', '/repos/$repo/releases/latest'));
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final data = jsonDecode(await response.transform(utf8.decoder).join());
    return data is Map<String, dynamic> ? data : null;
  } on IOException {
    return null;
  } on FormatException {
    return null;
  } finally {
    client.close();
  }
}

/// El archivo de [release] para [system], con la huella que publica GitHub.
/// Null si falta, si no trae huella o si no viene de las publicaciones de
/// Vertiz.
({String name, Uri url, String sha256})? findPackage(
    Map<String, dynamic> release,
    {String? system}) {
  final name = switch (system ?? Platform.operatingSystem) {
    'android' => 'Vertiz-android.apk',
    'macos' => 'Vertiz-mac.zip',
    'windows' => 'Vertiz-windows.zip',
    _ => null,
  };
  for (final asset in release['assets'] as List? ?? const []) {
    if (asset case {
      'name': final String found,
      'browser_download_url': final String url,
      'digest': final String digest,
    } when found == name) {
      final hash = RegExp(r'^sha256:([0-9a-f]{64})$').firstMatch(digest)?[1];
      const origin = 'https://github.com/$_repo/releases/download/';
      return hash == null || !url.startsWith(origin)
          ? null
          : (name: found, url: Uri.parse(url), sha256: hash);
    }
  }
  return null;
}

/// Abre [page] en el navegador.
Future<void> openPage(String page) async {
  if (Platform.isAndroid) {
    await Android.browse(page);
  } else if (Platform.isWindows) {
    await Process.run(
        'rundll32', ['url.dll,FileProtocolHandler', page]);
  } else if (Platform.isMacOS) {
    await Process.run('open', [page]);
  }
}
