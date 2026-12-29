/// Actualiza Vertiz desde la propia app: baja la versión publicada, comprueba
/// que llegó entera y la pone en el lugar de esta.
library;

import 'dart:io';

import 'package:flutter/services.dart';

import 'android.dart';
import 'update.dart';

class UpdateException implements Exception {
  UpdateException(this.message);

  final String message;
}

/// Baja e instala la última versión. En el computador, Vertiz se cierra y se
/// abre ya actualizada; en Android, el sistema pide confirmarlo.
Future<void> installUpdate(void Function(double) onProgress) async {
  final release = await fetchRelease();
  final package = release == null ? null : findPackage(release);
  if (package == null) {
    throw UpdateException('No se pudo encontrar la versión nueva.');
  }
  final folder = await Directory.systemTemp.createTemp('vertiz');
  try {
    final file = File([folder.path, package.name].join(Platform.pathSeparator));
    await downloadFile(package.url, file, onProgress);
    if (await sha256Of(file) != package.sha256) {
      throw UpdateException('La descarga llegó dañada. Inténtalo de nuevo.');
    }
    if (Platform.isAndroid) return await Android.install(file.path);
    final program = File(Platform.resolvedExecutable);
    if (Platform.isMacOS) {
      final app = program.parent.parent.parent;
      await replaceMacApp(file, app);
      await _reopenMac(app);
    } else {
      await _replaceWindows(file, program);
    }
  } on IOException {
    throw UpdateException('No se pudo actualizar. Revisa tu internet y que '
        'Vertiz pueda escribir en su carpeta.');
  } on PlatformException catch (e) {
    throw UpdateException('Android no pudo instalarla: ${e.message}');
  } finally {
    await folder.delete(recursive: true);
  }
  exit(0);
}

/// Guarda [url] en [file] y avisa de cuánto lleva, de 0 a 1.
Future<void> downloadFile(
    Uri url, File file, void Function(double) onProgress) async {
  final client = HttpClient()
    ..userAgent = 'Vertiz'
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != 200) {
      throw HttpException('Respuesta ${response.statusCode}', uri: url);
    }
    var received = 0;
    await response.timeout(const Duration(seconds: 30), onTimeout: (sink) {
      sink
        ..addError(HttpException('La descarga se detuvo', uri: url))
        ..close();
    }).map((chunk) {
      received += chunk.length;
      if (response.contentLength > 0) {
        onProgress(received / response.contentLength);
      }
      return chunk;
    }).pipe(file.openWrite());
  } finally {
    client.close(force: true);
  }
}

/// La huella de [file], con la herramienta que ya trae cada sistema.
Future<String> sha256Of(File file) async {
  if (Platform.isAndroid) return Android.sha256(file.path);
  final result = Platform.isWindows
      ? await Process.run(_system('certutil.exe'),
          ['-hashfile', file.path, 'SHA256'])
      : await Process.run('/usr/bin/shasum', ['-a', '256', file.path]);
  return RegExp(r'\b[0-9a-f]{64}\b').stringMatch('${result.stdout}') ?? '';
}

String _system(String program) =>
    '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}\\System32\\$program';

Future<void> _run(String program, List<String> args) async {
  final result = await Process.run(program, args);
  if (result.exitCode != 0) {
    throw ProcessException(program, args, '${result.stderr}', result.exitCode);
  }
}

/// Pone la app que viene en [zip] en el lugar de [app]. Si algo falla, [app]
/// queda como estaba.
Future<void> replaceMacApp(File zip, Directory app) async {
  if (app.path.contains('/AppTranslocation/')) {
    throw UpdateException(
        'Mueve Vertiz a la carpeta Aplicaciones, ábrela y reintenta.');
  }
  // Al lado de la app: así cambiar una por otra es solo cambiar el nombre.
  final work = await app.parent.createTemp('.vertiz-');
  try {
    await _run('/usr/bin/ditto', ['-x', '-k', zip.path, work.path]);
    final fresh = Directory('${work.path}/Vertiz.app');
    await _run('/usr/bin/codesign', ['--verify', '--deep', fresh.path]);
    final old = await Directory(app.path).rename('${work.path}/anterior.app');
    try {
      await fresh.rename(app.path);
    } on IOException {
      await old.rename(app.path);
      rethrow;
    }
  } finally {
    await work.delete(recursive: true);
  }
}

/// Espera a que esta Vertiz se cierre y abre la nueva.
Future<void> _reopenMac(Directory app) => Process.start(
      '/bin/sh',
      [
        '-c',
        r'while kill -0 "$0" 2>/dev/null; do sleep 0.2; done; open "$1"',
        '$pid',
        app.path,
      ],
      mode: ProcessStartMode.detached,
    );

/// Windows no deja cambiar un programa abierto: lo cambia PowerShell en
/// cuanto Vertiz se cierra, y luego la abre.
Future<void> _replaceWindows(File zip, File program) async {
  final folder = program.parent;
  // Falla aquí, y no con Vertiz ya cerrada, si no se puede escribir.
  final fresh = await folder.createTemp('.vertiz-');
  try {
    await _run(_system('tar.exe'), ['-xf', zip.path, '-C', fresh.path]);
    if (!File('${fresh.path}\\Vertiz.exe').existsSync()) {
      throw UpdateException('La versión nueva llegó incompleta.');
    }
    // Sin `detached`: PowerShell no arranca si no tiene consola. Igual sigue
    // vivo al cerrarse Vertiz.
    await Process.start(
      _system(r'WindowsPowerShell\v1.0\powershell.exe'),
      ['-NoProfile', '-NonInteractive', '-Command', windowsSwap],
      environment: {
        'VERTIZ_PID': '$pid',
        'VERTIZ_NEW': fresh.path,
        'VERTIZ_DIR': folder.path,
        'VERTIZ_EXE': program.path,
      },
    );
  } catch (_) {
    await fresh.delete(recursive: true);
    rethrow;
  }
}

/// Las rutas van en variables: así un espacio o una comilla no la rompen.
const windowsSwap = r'''
Wait-Process -Id $env:VERTIZ_PID -Timeout 60 -ErrorAction SilentlyContinue
Get-ChildItem -LiteralPath $env:VERTIZ_NEW | Copy-Item -Destination $env:VERTIZ_DIR -Recurse -Force
Remove-Item -LiteralPath $env:VERTIZ_NEW -Recurse -Force
Start-Process -FilePath $env:VERTIZ_EXE -WorkingDirectory $env:VERTIZ_DIR
''';
