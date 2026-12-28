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

  static Future<void> start() async {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'shared':
          shared.value = call.arguments as String;
        case 'line':
          final data = call.arguments as Map;
          _listeners[data['id']]?.call(data['line'] as String);
      }
    });
    final data = (await _channel.invokeMapMethod<String, String?>('start'))!;
    downloads = data['downloads']!;
    files = data['files']!;
    shared.value = data['shared'];
  }

  static String newId() => 'descarga-${_count++}';

  /// Ejecuta yt-dlp. [onLine] recibe cada línea mientras avanza.
  static Future<({bool ok, String out, String err})> run(
    List<String> args, {
    required String id,
    void Function(String)? onLine,
  }) async {
    if (onLine != null) _listeners[id] = onLine;
    try {
      final data = (await _channel
          .invokeMapMethod<String, Object?>('run', {'id': id, 'args': args}))!;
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

  /// Actualiza yt-dlp. Devuelve false si ya estaba al día.
  static Future<bool> update() async =>
      await _channel.invokeMethod<String>('update') == 'DONE';

  static Future<void> open(String path) =>
      _channel.invokeMethod('open', {'path': path});
}
