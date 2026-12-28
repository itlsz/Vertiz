import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'board.dart';
import 'downloader.dart';
import 'ticket.dart';

/// Dónde está abierta la cuenta: un navegador o un archivo de cookies.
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
    final file = await openFile(acceptedTypeGroups: const [
      XTypeGroup(
          label: 'cookies.txt',
          extensions: ['txt'],
          uniformTypeIdentifiers: ['public.plain-text']),
    ]);
    if (file != null) onPick(cookieFile: file.path);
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
              _file),
        ],
      );
}
