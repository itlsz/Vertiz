import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications_windows/flutter_local_notifications_windows.dart';

/// Muestra un aviso del sistema en Windows y Mac, solo si no se está mirando
/// Vertiz. Un fallo aquí nunca debe estropear una descarga terminada.
Future<void> showNotice(String title, String body) async {
  final app = WidgetsBinding.instance.lifecycleState;
  if (app == null || app == AppLifecycleState.resumed) return;
  try {
    if (Platform.isMacOS) {
      await _channel.invokeMethod('show', {'title': title, 'body': body});
    } else if (Platform.isWindows) {
      if (await _ready) {
        await _windows.show(id: _count++, title: title, body: body);
      }
    }
  } catch (e) {
    debugPrint('No se pudo mostrar el aviso: $e');
  }
}

const _channel = MethodChannel('vertiz/notice');
final _windows = FlutterLocalNotificationsWindows();
int _count = 0;

final _ready = _windows.initialize(
  settings: const WindowsInitializationSettings(
    appName: 'Vertiz',
    appUserModelId: 'itlsz.Vertiz',
    guid: '44357f29-1e90-4725-9b7c-345306694413',
  ),
);
