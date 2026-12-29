import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Lo que en Android hace MainActivity.kt: correr el motor, abrir archivos y
/// recibir los enlaces compartidos desde otras apps.
abstract final class Android {
  static const _channel = MethodChannel('vertiz/engine');

  static String downloads = '';
  static String files = '';

  /// Texto compartido con Vertiz que todavía no se ha usado.
  static final shared = ValueNotifier<String?>(null);

  static final _listeners = <String, void Function(String)>{};
  static int _count = 0;

  /// Se llama al pulsar "Cancelar" en la notificación.
  static void Function()? onCancel;

  /// Muestra o actualiza el boleto de avance y mantiene viva la app.
  static Future<void> progress(String title, int percent, int waiting) =>
      _channel.invokeMethod('progress',
          {'title': title, 'percent': percent, 'waiting': waiting});

  /// Quita el avance; con [title], avisa de que llegó o falló.
  static Future<void> finish({String? title, bool failed = false}) =>
      _channel.invokeMethod('finish', {'title': title, 'failed': failed});

  static Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'shared':
          shared.value = call.arguments as String;
        case 'cancel':
          onCancel?.call();
        case 'line':
          final data = call.arguments as Map;
          _listeners[data['id']]?.call(data['line'] as String);
      }
    });
    final data = (await _channel.invokeMapMethod<String, String?>('start'))!;
    downloads = data['downloads']!;
    files = data['files']!;
    // El enlace pudo llegar mientras se esperaba: un vacío no debe borrarlo.
    shared.value = data['shared'] ?? shared.value;
  }

  static String newId() => 'descarga-${_count++}';

  /// Ejecuta yt-dlp o, con [photos], el motor de fotos. [onLine] recibe cada
  /// línea mientras avanza.
  static Future<({bool ok, String out, String err})> run(
    List<String> args, {
    required String id,
    bool photos = false,
    void Function(String)? onLine,
  }) async {
    if (onLine != null) _listeners[id] = onLine;
    try {
      final data = (await _channel.invokeMapMethod<String, Object?>(
          'run', {'id': id, 'args': args, 'photos': photos}))!;
      return (
        ok: data['ok'] as bool,
        out: data['out'] as String,
        err: data['err'] as String,
      );
    } finally {
      _listeners.remove(id);
    }
  }

  static Future<void> cancel(String id) =>
      _channel.invokeMethod('cancel', {'id': id});

  /// Pone al día yt-dlp o, con [photos], el motor de fotos.
  static Future<void> update({bool photos = false}) =>
      _channel.invokeMethod('update', {'photos': photos});

  /// La versión de yt-dlp en uso.
  static Future<String?> engineVersion() =>
      _channel.invokeMethod('engineVersion');

  /// La del motor de fotos; null si aún no se ha usado.
  static Future<String?> photosVersion() =>
      _channel.invokeMethod('photosVersion');

  static Future<void> open(String path) =>
      _channel.invokeMethod('open', {'path': path});

  /// Abre Instagram para entrar con la cuenta. Devuelve el archivo con la
  /// sesión, o null si se cerró sin entrar.
  static Future<String?> signIn() => _channel.invokeMethod('signIn');

  /// Borra del teléfono la sesión de Instagram.
  static Future<void> signOut() => _channel.invokeMethod('signOut');

  /// La huella SHA-256 de un archivo.
  static Future<String> sha256(String path) async =>
      (await _channel.invokeMethod<String>('sha256', {'path': path}))!;

  /// Entrega el APK a Android, que pide confirmar la instalación.
  static Future<void> install(String path) =>
      _channel.invokeMethod('install', {'path': path});

  /// Abre una página en el navegador.
  static Future<void> browse(String url) =>
      _channel.invokeMethod('browse', {'url': url});
}
