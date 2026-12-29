/// Los enlaces que llegan de fuera: compartidos, arrastrados o copiados.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'downloader.dart';

abstract final class Links {
  static const _channel = MethodChannel('vertiz/links');

  /// Texto que llegó a Vertiz y todavía no se ha usado.
  static final incoming = ValueNotifier<String?>(null);

  /// Recibe lo que se suelta sobre la ventana, en Windows y Mac.
  static void listen() => _channel.setMethodCallHandler((call) async {
        if (call.method == 'dropped') incoming.value = call.arguments as String;
      });

  /// Algo que identifica la copia actual si es un enlace, o null si no lo es.
  /// En Mac y Android se pregunta sin leerla: leerla hace que el sistema avise.
  static Future<Object?> copied() async {
    try {
      if (Platform.isAndroid || Platform.isMacOS) {
        return await _channel.invokeMethod<Object>('copied');
      }
      final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      return text == null || extractUrls(text).isEmpty ? null : text;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
