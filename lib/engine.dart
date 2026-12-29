/// Los programas que hacen el trabajo y cómo se ponen al día.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'android.dart';
import 'downloader.dart';
import 'update.dart';

/// Cada programa con su nombre en WinGet; en Homebrew se llama igual.
const _winget = {
  'yt-dlp': 'yt-dlp.yt-dlp',
  'gallery-dl': 'mikf.gallery-dl',
  'ffmpeg': 'yt-dlp.FFmpeg',
  'deno': 'DenoLand.Deno',
};

/// Lo que se puede actualizar aparte. En Android lo demás viene con la app.
List<String> get enginePrograms =>
    Platform.isAndroid ? const ['yt-dlp', 'gallery-dl'] : _winget.keys.toList();

/// Los programas que faltan. En Android el motor viene con la app.
List<String> missingPrograms() => Platform.isAndroid
    ? const []
    : [
        for (final name in enginePrograms)
          if (findTool(name) == null) name,
      ];

/// Quien instala el motor: viene con Windows; en Mac hay que tener Homebrew.
final installer = Platform.isWindows ? 'WinGet' : 'Homebrew';

/// De dónde se baja, de su sitio oficial, si no está.
final installerPage = Platform.isWindows
    ? 'https://aka.ms/getwinget'
    : 'https://github.com/Homebrew/brew/releases/latest/download/Homebrew.pkg';

Future<bool> hasInstaller() async {
  if (!Platform.isWindows) return findTool('brew') != null;
  try {
    return (await Process.run('winget', ['--version'])).exitCode == 0;
  } on ProcessException {
    return false;
  }
}

/// Los programas con una versión nueva. Null si no se pudo saber.
Future<List<String>?> outdatedPrograms() async {
  try {
    if (Platform.isAndroid) {
      final photos = await Android.photosVersion();
      final (video, gallery) = await (
        fetchTag('yt-dlp/yt-dlp'),
        fetchTag('mikf/gallery-dl'),
      ).wait;
      if (video == null || gallery == null) return null;
      return [
        if (await Android.engineVersion() != video) 'yt-dlp',
        // Sin usar todavía no hay nada que actualizar: se baja el último.
        if (photos != null && isNewer(gallery, photos)) 'gallery-dl',
      ];
    }
    return Platform.isWindows ? await _outdatedWinget() : await _outdatedBrew();
  } on ProcessException {
    return null;
  } on PlatformException {
    return null;
  } on FormatException {
    return null;
  }
}

Future<List<String>> _outdatedWinget() async {
  // Se pide la lista entera: por nombre exacto, a algunos no los encuentra.
  final result = await Process.run('winget',
      ['list', '--upgrade-available', '--disable-interactivity']);
  return parseWinget('${result.stdout}');
}

/// Los programas que salen en la tabla de WinGet. Sus títulos cambian con el
/// idioma; los nombres de los programas no.
List<String> parseWinget(String table) {
  final words = table.split(RegExp(r'\s+')).toSet();
  return [
    for (final MapEntry(key: name, value: id) in _winget.entries)
      if (words.contains(id)) name,
  ];
}

Future<List<String>?> _outdatedBrew() async {
  final brew = findTool('brew');
  if (brew == null) return null;
  final prefix = File(brew).parent.parent.path;
  final installed = [
    for (final name in enginePrograms)
      if (Directory('$prefix/opt/$name').existsSync()) name,
  ];
  if (installed.isEmpty) return const [];
  final result =
      await Process.run(brew, ['outdated', '--json=v2', ...installed]);
  // Su código de salida no sirve: también da error cuando sí hay atrasados.
  return parseBrew('${result.stdout}');
}

/// Los nombres que da `brew outdated --json=v2`, sin los que se fijaron.
List<String> parseBrew(String json) => [
      for (final formula in (jsonDecode(json) as Map)['formulae'] as List)
        if (formula['pinned'] != true) formula['name'] as String,
    ];

/// Instala [program]. Que haya quedado se comprueba con [missingPrograms].
Future<void> installProgram(String program) async {
  // Otro pudo traerlo consigo: yt-dlp instala ffmpeg y deno en Windows.
  if (findTool(program) != null) return;
  try {
    await (Platform.isWindows
        ? _wingetInstall(program)
        : Process.run(findTool('brew') ?? 'brew', ['install', program]));
  } on ProcessException {
    return;
  }
}

/// Instala o actualiza: "upgrade" no encuentra a algunos.
Future<ProcessResult> _wingetInstall(String program) => Process.run('winget', [
      'install',
      '--id',
      _winget[program]!,
      '-e',
      '--accept-source-agreements',
      '--accept-package-agreements',
      '--disable-interactivity',
    ]);

/// Actualiza [programs]. Devuelve false si alguno no se pudo.
Future<bool> updatePrograms(List<String> programs) async {
  try {
    if (Platform.isAndroid) {
      for (final name in programs) {
        await Android.update(photos: name == 'gallery-dl');
      }
      return true;
    }
    if (!Platform.isWindows) {
      final result = await Process.run(
          findTool('brew') ?? 'brew', ['upgrade', ...programs]);
      return result.exitCode == 0;
    }
    var done = true;
    for (final name in programs) {
      final result = await _wingetInstall(name);
      done = done && result.exitCode == 0;
    }
    return done;
  } on ProcessException {
    return false;
  } on PlatformException {
    return false;
  }
}
