import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'android.dart';
import 'board.dart';
import 'downloader.dart';
import 'sources.dart';
import 'ticket.dart';

/// Lo que aparece junto a un fallo que se arregla con la cuenta de la persona.
class SessionHelp extends StatelessWidget {
  const SessionHelp(this.url, {super.key, required this.onPick});

  final String url;
  final void Function({String cookies, String cookieFile}) onPick;

  @override
  Widget build(BuildContext context) {
    final instagram = isInstagram(url);
    // En el teléfono solo se puede entrar en Instagram.
    if (Platform.isAndroid && !instagram) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SessionPicker(onPick: onPick),
        const SizedBox(height: 4),
        Opacity(
          opacity: 0.7,
          child: Text(
            instagram
                ? 'Tu sesión se queda en este equipo y solo se usa con '
                      'Instagram.'
                : 'Queda guardada en el cajón Red, para todas las descargas.',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}

/// Dónde está abierta la cuenta: un navegador o un archivo de cookies. En
/// Android se entra en Instagram desde la app.
class SessionPicker extends StatelessWidget {
  const SessionPicker({
    super.key,
    required this.onPick,
    this.tune = const Tune(),
    this.none = false,
  });

  final void Function({String cookies, String cookieFile}) onPick;

  /// Lo elegido ahora, para marcarlo.
  final Tune tune;

  /// Si se ofrece "Ninguno".
  final bool none;

  Future<void> _file() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'cookies.txt',
          extensions: ['txt'],
          uniformTypeIdentifiers: ['public.plain-text'],
        ),
      ],
    );
    if (file != null) onPick(cookieFile: file.path);
  }

  Future<void> _signIn() async {
    final file = await Android.signIn();
    if (file != null) onPick(cookieFile: file);
  }

  Future<void> _signOut() async {
    await Android.signOut();
    onPick();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    selectedColor: amber,
    backgroundColor: ivory,
    labelStyle: const TextStyle(color: ink),
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      if (Platform.isAndroid) ...[
        _chip('Entrar en Instagram', false, _signIn),
        if (tune.hasSession) _chip('Cerrar sesión', false, _signOut),
      ] else ...[
        if (none) _chip('Ninguno', !tune.hasSession, () => onPick()),
        for (final (value, label) in [
          ('firefox', 'Firefox'),
          ('chrome', 'Chrome'),
          ('edge', 'Edge'),
          ('brave', 'Brave'),
          if (Platform.isMacOS) ('safari', 'Safari'),
        ])
          _chip(label, tune.cookies == value, () => onPick(cookies: value)),
        _chip(
          tune.cookieFile.isEmpty
              ? 'Archivo…'
              : tune.cookieFile.split(Platform.pathSeparator).last,
          tune.cookieFile.isNotEmpty,
          _file,
        ),
      ],
    ],
  );
}
