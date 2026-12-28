/// El aviso de versión nueva: qué versión es esta y cuál es la última.
library;

import 'dart:convert';
import 'dart:io';

import 'android.dart';

/// La misma de pubspec.yaml; una prueba comprueba que coincidan.
const appVersion = '0.3.0';

const releasesPage = 'https://github.com/itlsz/Vertiz/releases/latest';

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

/// La última versión publicada, como "0.4.0". Null si no se pudo saber.
/// Solo se pide la página pública de GitHub: no se envía nada de la persona.
Future<String?> fetchLatest() async {
  final client = HttpClient()
    ..userAgent = 'Vertiz'
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.getUrl(
        Uri.https('api.github.com', '/repos/itlsz/Vertiz/releases/latest'));
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final data = jsonDecode(await response.transform(utf8.decoder).join());
    final tag = data is Map ? '${data['tag_name']}' : '';
    return _numbers(tag)?.join('.');
  } on IOException {
    return null;
  } on FormatException {
    return null;
  } finally {
    client.close();
  }
}

/// Abre la página de descargas en el navegador.
Future<void> openReleases() async {
  if (Platform.isAndroid) {
    await Android.browse(releasesPage);
  } else if (Platform.isWindows) {
    await Process.run(
        'rundll32', ['url.dll,FileProtocolHandler', releasesPage]);
  } else if (Platform.isMacOS) {
    await Process.run('open', [releasesPage]);
  }
}
