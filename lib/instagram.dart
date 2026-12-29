import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';

import 'android.dart';
import 'downloader.dart';

/// La sesión de Instagram. Se entra en su propia página, dentro de Vertiz:
/// leer la del navegador lo impiden macOS y, en Windows, Chrome y Edge.
///
/// Vertiz no ve la contraseña: solo guarda la sesión, en este equipo.
abstract final class Instagram {
  static bool _open = false;

  /// Abre Instagram para entrar con la cuenta. Devuelve el archivo con la
  /// sesión, o null si se cerró sin entrar.
  static Future<String?> signIn() =>
      Platform.isAndroid ? Android.signIn() : _signInDesktop();

  /// Borra del equipo la sesión de Instagram.
  static Future<void> signOut() async {
    if (Platform.isAndroid) return Android.signOut();
    final file = File(_path('instagram.txt'));
    if (file.existsSync()) file.deleteSync();
  }

  static Future<String?> _signInDesktop() async {
    if (_open) {
      throw DownloadException('La ventana de Instagram ya está abierta.');
    }
    _open = true;
    // Windows guarda la página en una carpeta, que se borra al terminar.
    final options = WindowsWebviewOptions(userDataFolder: _path('Instagram'));
    try {
      if (!await WebviewWindow.isWebviewAvailable()) {
        throw DownloadException(
            'Falta WebView2, de Microsoft, para abrir Instagram. Instálalo o '
            'usa un archivo de cookies.');
      }
      final session = await _waitForSession(options);
      return session == null ? null : await _save(session);
    } finally {
      await WebviewWindow.clearAll(windows: options);
      _open = false;
    }
  }

  /// Muestra la página hasta que aparece la sesión o se cierra la ventana.
  static Future<String?> _waitForSession(WindowsWebviewOptions options) async {
    final page = await WebviewWindow.create(
      configuration: CreateConfiguration(
        windowWidth: 480,
        windowHeight: 760,
        title: 'Instagram',
        windows: options,
      ),
    );
    var closed = false;
    var failed = false;
    page.onClose.whenComplete(() => closed = true);
    page.onLoadError.listen((_) => failed = true);
    // Solo páginas seguras: nada de abrir otras apps.
    await page.setOnUrlRequestCallback((url) => url.startsWith('https://'));
    await page.launch('https://www.instagram.com/accounts/login/');
    while (!closed) {
      String? session;
      try {
        session = sessionFrom(await page.getAllCookies());
      } catch (_) {
        // La ventana se está abriendo o cerrando: se mira en la próxima vuelta.
      }
      if (session != null || failed) await page.close();
      if (session != null) return session;
      if (failed) {
        throw DownloadException(
            'No se pudo abrir Instagram. Revisa tu internet y reintenta.');
      }
      await Future.any([page.onClose, Future.delayed(_pause)]);
    }
    return null;
  }

  static Future<String> _save(String session) async {
    final file = File(_path('instagram.txt'));
    file.createSync(recursive: true);
    // En Mac los archivos nuevos los puede leer cualquier cuenta del equipo.
    if (Platform.isMacOS) await Process.run('chmod', ['600', file.path]);
    file.writeAsStringSync(session, flush: true);
    return file.path;
  }

  static String _path(String name) {
    final env = Platform.environment;
    final base = Platform.isWindows
        ? env['LOCALAPPDATA']
        : '${env['HOME']}/Library/Application Support';
    return [base, 'Vertiz', name].join(Platform.pathSeparator);
  }

  static const _pause = Duration(seconds: 1);
}

/// La sesión de Instagram en el formato cookies.txt que entiende el motor, o
/// null si todavía no se ha entrado.
String? sessionFrom(List<WebviewCookie> cookies) {
  final own = cookies.where((cookie) =>
      '.${cookie.domain}'.endsWith('.instagram.com') &&
      cookie.value.isNotEmpty);
  if (!own.any((cookie) => cookie.name == 'sessionid')) return null;
  final year = DateTime.now().add(const Duration(days: 365));
  String flag(bool value) => value ? 'TRUE' : 'FALSE';
  return [
    '# Netscape HTTP Cookie File',
    for (final cookie in own)
      [
        cookie.domain,
        flag(cookie.domain.startsWith('.')),
        cookie.path,
        flag(cookie.secure),
        // Las que duran hasta cerrar la página llegan sin fecha útil.
        (cookie.sessionOnly ? year : cookie.expires ?? year)
                .millisecondsSinceEpoch ~/
            1000,
        cookie.name,
        cookie.value,
      ].join('\t'),
    '',
  ].join('\n');
}
