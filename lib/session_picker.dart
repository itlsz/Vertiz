import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import 'board.dart';
import 'downloader.dart';
import 'instagram.dart';
import 'sources.dart';
import 'ticket.dart';

typedef OnPickSession = void Function({String cookies, String cookieFile});

/// Lo que aparece junto a un fallo que se arregla con la cuenta de la persona.
class SessionHelp extends StatelessWidget {
  const SessionHelp(this.url, {super.key, required this.onPick});

  final String url;
  final OnPickSession onPick;

  @override
  Widget build(BuildContext context) {
    final instagram = isInstagram(url);
    // En el teléfono solo se puede entrar en Instagram.
    if (Platform.isAndroid && !instagram) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        instagram
            ? InstagramPicker(onPick: onPick)
            : SessionPicker(onPick: onPick),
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

/// Entrar en Instagram desde Vertiz o, en el computador, con un archivo.
class InstagramPicker extends StatefulWidget {
  const InstagramPicker({
    super.key,
    required this.onPick,
    this.tune = const Tune(),
  });

  final OnPickSession onPick;

  /// Lo elegido ahora: con sesión, se ofrece cerrarla.
  final Tune tune;

  @override
  State<InstagramPicker> createState() => _InstagramPickerState();
}

class _InstagramPickerState extends State<InstagramPicker> {
  bool _waiting = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _waiting = true;
      _error = null;
    });
    String? error;
    try {
      final file = await Instagram.signIn();
      if (file != null) widget.onPick(cookieFile: file);
    } on DownloadException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'No se pudo abrir la ventana de Instagram.';
    }
    if (!mounted) return;
    setState(() {
      _waiting = false;
      _error = error;
    });
  }

  Future<void> _signOut() async {
    await Instagram.signOut();
    widget.onPick();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        children: [
          if (widget.tune.hasSession)
            _Chip('Cerrar sesión', onTap: _signOut)
          else ...[
            _Chip(
              _waiting ? 'Entra en la otra ventana' : 'Entrar en Instagram',
              onTap: _waiting ? null : _signIn,
            ),
            if (!Platform.isAndroid)
              _Chip('Archivo…', onTap: () => _pickFile(widget.onPick)),
          ],
        ],
      ),
      if (_error case final error?) Text(error),
    ],
  );
}

/// Dónde está abierta la cuenta de otros sitios: un navegador o un archivo.
class SessionPicker extends StatelessWidget {
  const SessionPicker({
    super.key,
    required this.onPick,
    this.tune = const Tune(),
    this.none = false,
  });

  final OnPickSession onPick;

  /// Lo elegido ahora, para marcarlo.
  final Tune tune;

  /// Si se ofrece "Ninguno".
  final bool none;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    children: [
      if (none)
        _Chip('Ninguno', selected: !tune.hasSession, onTap: () => onPick()),
      for (final (value, label) in [
        ('firefox', 'Firefox'),
        ('chrome', 'Chrome'),
        ('edge', 'Edge'),
        ('brave', 'Brave'),
        if (Platform.isMacOS) ('safari', 'Safari'),
      ])
        _Chip(
          label,
          selected: tune.cookies == value,
          onTap: () => onPick(cookies: value),
        ),
      _Chip(
        tune.cookieFile.isEmpty
            ? 'Archivo…'
            : tune.cookieFile.split(Platform.pathSeparator).last,
        selected: tune.cookieFile.isNotEmpty,
        onTap: () => _pickFile(onPick),
      ),
    ],
  );
}

Future<void> _pickFile(OnPickSession onPick) async {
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

class _Chip extends StatelessWidget {
  const _Chip(this.label, {required this.onTap, this.selected = false});

  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    selectedColor: amber,
    backgroundColor: ivory,
    disabledColor: ivory,
    labelStyle: const TextStyle(color: ink),
    onSelected: onTap == null ? null : (_) => onTap!(),
  );
}
