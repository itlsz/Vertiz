import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'downloader.dart';
import 'update.dart';
import 'engine.dart';
import 'glyphs.dart';
import 'links.dart';
import 'session_picker.dart';
import 'sources.dart';
import 'ticket.dart';
import 'board.dart';
import 'drawers.dart';

class DownloadPage extends StatefulWidget {
  const DownloadPage(this.state, {super.key});

  final AppState state;

  @override
  State<DownloadPage> createState() => _DownloadPageState();
}

class _DownloadPageState extends State<DownloadPage> {
  final _links = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  MediaInfo? _info;
  final _selected = <String>{};
  bool _playlist = false;
  bool _loading = false;
  Timer? _timer;
  int _request = 0;
  String? _error;

  /// Si el fallo de la vista previa se arregla con la cuenta.
  bool _needsSession = false;
  String? _engineError;

  /// Si lo marcado lo pidió el enlace y no la persona.
  bool _adapted = false;

  /// La copia que es un enlace, y la última que ya se usó.
  Object? _copy;
  static Object? _usedCopy;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    Links.incoming.addListener(_useIncoming);
    WidgetsBinding.instance.addPostFrameCallback((_) => _useIncoming());
    _life = AppLifecycleListener(onResume: _lookCopied);
    _lookCopied();
  }

  /// Mira si hay un enlace copiado que todavía no se haya usado.
  Future<void> _lookCopied() async {
    final copy = await Links.copied();
    if (mounted) setState(() => _copy = copy);
  }

  /// Lo copiado ya se usó, o ya no hace falta ofrecerlo.
  void _forgetCopied() => _usedCopy = _copy ?? _usedCopy;

  /// Lo que llegó desde "Compartir" en otra app o se soltó en la ventana.
  void _useIncoming() {
    final text = Links.incoming.value;
    if (text == null || !mounted) return;
    Links.incoming.value = null;
    final urls = extractUrls(text);
    if (urls.isEmpty) return;
    // Al compartir, algunas apps añaden otros enlaces suyos después.
    _links.text = Platform.isAndroid ? urls.first : urls.join('\n');
    _reset();
  }

  @override
  void dispose() {
    Links.incoming.removeListener(_useIncoming);
    _life.dispose();
    _timer?.cancel();
    _links.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  /// Si cambian los enlaces, la vista previa anterior ya no sirve. Con un
  /// solo enlace se consulta sola, tras una pausa para no hacerlo por tecla.
  void _reset() {
    _timer?.cancel();
    _request++;
    setState(() {
      _info = null;
      _error = null;
      _needsSession = false;
      _loading = false;
    });
    final urls = extractUrls(_links.text);
    // Los enlaces que solo pueden ser fotos cambian solos a esa pestaña.
    final photos = urls.length == 1 && looksLikePhotos(urls.single);
    if (photos && widget.state.choice != Choice.photos) {
      _adapt(Choice.photos);
    } else if (!photos && _adapted) {
      // Y con otro enlace vuelve lo de siempre.
      _adapted = false;
      widget.state.adapt(widget.state.usual);
    }
    if (urls.length == 1 && widget.state.choice != Choice.photos) {
      _timer = Timer(const Duration(milliseconds: 700), _preview);
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || !mounted) return;
    _forgetCopied();
    _links.text =
        _links.text.isEmpty ? text : '${_links.text.trimRight()}\n$text';
    _reset();
  }

  /// Lo que falta del motor, con el botón que lo instala.
  Widget _engineTicket() {
    final state = widget.state;
    final installing = state.installing;
    return NoticeTicket(
      title: 'FALTA EL MOTOR',
      detail: installing != null
          ? 'Instalando $installing. Puede tardar unos minutos.'
          : _engineError ??
              'Vertiz lo necesita para descargar. Se instala con $installer'
                  '${Platform.isWindows ? ' y aceptas sus licencias' : ''}: '
                  '${state.missing.join(', ')}.',
      action: state.updating
          ? 'ESPERA'
          : state.needsInstaller
              ? 'BAJAR'
              : 'INSTALAR',
      onTap: state.updating ? null : _installEngine,
    );
  }

  Future<void> _installEngine() async {
    if (widget.state.needsInstaller) return openPage(installerPage);
    setState(() => _engineError = null);
    final error = await widget.state.installEngine();
    if (mounted) setState(() => _engineError = error);
  }

  Widget _sessionHelp(String url) => SessionHelp(
        url,
        onPick: ({cookies = '', cookieFile = ''}) {
          widget.state
              .useSession(url, cookies: cookies, cookieFile: cookieFile);
          // Al entrar en Instagram se pudo haber cambiado de página.
          if (mounted) _preview();
        },
      );

  Future<void> _preview() async {
    _timer?.cancel();
    final request = ++_request;
    final urls = extractUrls(_links.text);
    if (urls.length != 1) {
      setState(() => _error = 'Para ver los detalles, deja un solo enlace.');
      return;
    }
    setState(() {
      _loading = true;
      _info = null;
      _error = null;
      _needsSession = false;
    });
    MediaInfo? info;
    String? error;
    var needsSession = false;
    try {
      info = await widget.state.downloader
          .probe(urls.single,
              playlist: _playlist, tune: widget.state.tuneFor(urls.single));
    } on DownloadException catch (e) {
      error = e.message;
      needsSession = e.needsSession;
    } on PlatformException catch (e) {
      error = e.message ?? e.code;
    } on IOException catch (e) {
      error = '$e';
    }
    // El enlace pudo cambiar mientras se consultaba.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _info = info;
      _error = error;
      _needsSession = needsSession;
      _selected
        ..clear()
        ..addAll(info?.entries.map((entry) => entry.url) ?? const []);
      final choice = widget.state.choice;
      if (info != null && isSpotify(urls.single)) {
        if (!choice.isAudio) _adapt(widget.state.audio);
      } else if (info != null && !info.offers(choice)) {
        // La calidad de siempre no está: se marca la mayor que sí.
        _adapt(Choice.values.firstWhere(
            (c) => c.height != null && info!.offers(c),
            orElse: () => Choice.best));
      }
    });
  }

  /// El tramo pedido, null si no hay; lanza si está mal escrito.
  Section? _section() {
    if (_from.text.trim().isEmpty && _to.text.trim().isEmpty) return null;
    final start = _from.text.trim().isEmpty ? 0 : parseTime(_from.text);
    final end = _to.text.trim().isEmpty ? null : parseTime(_to.text);
    if (start == null ||
        (_to.text.trim().isNotEmpty && (end == null || end <= start))) {
      throw const FormatException(
          'Revisa el recorte. Escríbelo así: 1:20 y 2:05.');
    }
    return Section(start, end);
  }

  void _add() {
    final Section? section;
    try {
      section = _section();
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    final entries = _info?.entries ?? const <Entry>[];
    final urls = extractUrls(_links.text);
    if (entries.isEmpty && widget.state.choice != Choice.photos) {
      // Una lista nunca se baja entera sin haberla mostrado antes.
      final list = urls.any(looksLikeList);
      if (urls.length > 1 && list) {
        setState(() =>
            _error = 'Pega sola la lista o el canal, sin otros enlaces.');
        return;
      }
      if (_info?.isList ?? false) {
        setState(() => _error = 'No se pudieron leer los videos de esa lista.');
        return;
      }
      if (urls.length == 1 && _info == null && (list || _playlist)) {
        if (!_loading) _preview();
        setState(() => _error =
            'Es una lista: espera a que aparezca y marca los videos.');
        return;
      }
    }
    final text = entries.isEmpty ? _links.text : _selected.join('\n');
    if (widget.state.add(text, section: section) == 0) {
      setState(() => _error = entries.isEmpty
          ? 'Pega un enlace que empiece por http.'
          : 'Marca al menos un video de la lista.');
      return;
    }
    _forgetCopied();
    _links.clear();
    _from.clear();
    _to.clear();
    _reset();
  }

  void _choose(Choice choice) {
    _adapted = false;
    widget.state.choose(choice);
  }

  void _adapt(Choice choice) {
    _adapted = true;
    widget.state.adapt(choice);
  }

  static String _kind(Choice choice) => switch (choice) {
        Choice.best => 'La mayor',
        Choice.p2160 => 'Ultra',
        Choice.p1440 => 'Muy alta',
        Choice.p1080 => 'Full HD',
        Choice.p720 => 'HD',
        Choice.p480 => 'Normal',
        Choice.p360 => 'Ligero',
        Choice.p240 || Choice.p144 => 'Mínimo',
        Choice.mp3 => 'En todas partes',
        Choice.m4a => 'Original',
        Choice.flac => 'Sin pérdida',
        Choice.opus => 'Ligero',
        Choice.wav => 'Sin comprimir',
        Choice.photos => 'Fotos y carruseles',
      };

  /// La mayor resolución del enlace: lo que se baja al elegir "Mejor".
  int? get _top => _info?.heights.keys.fold<int>(0, (a, b) => a > b ? a : b);

  int? _bytes(Choice choice) => choice == Choice.best
      ? _info?.heights[_top]
      : _info?.sizeFor(choice);

  String _bestName() {
    final top = _top;
    if (top == null || top == 0) return 'La mayor';
    return switch (top) { 2160 => '4K', 1440 => '2K', _ => '${top}p' };
  }

  String _size(Choice choice) {
    final bytes = _bytes(choice);
    return bytes == null ? '' : '${(bytes / 1048576).ceil()} MB';
  }

  /// Con [running], el tablero muestra cuánto llevan las descargas en curso.
  Widget _board(bool running) {
    final info = _info;
    final current = widget.state.choice;
    // Sin datos aún, se muestran las calidades más comunes.
    const common = [
      Choice.best,
      Choice.p1080,
      Choice.p720,
      Choice.p480,
      Choice.p360,
    ];
    final largest = Choice.values
        .where((c) => c.isAudio == current.isAudio)
        .map((c) => _bytes(c) ?? 0)
        .fold(0, (a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      decoration: BoxDecoration(
        color: night,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: FlapText(
              running
                  ? 'Bajando ${((widget.state.progress ?? 0) * 100).round()}%'
                  : 'Salidas',
              color: gold,
              size: 24,
            ),
          ),
          if (running)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(
                  value: widget.state.progress, color: amber),
            ),
          const SizedBox(height: 12),
          if (current == Choice.photos)
            Ticket(
              label: 'Fotos',
              detail: 'Todas las del enlace',
              weight: '',
              share: null,
              selected: true,
              onTap: () {},
            ),
          for (final choice in Choice.values)
            if (current != Choice.photos &&
                choice != Choice.photos &&
                choice.isAudio == current.isAudio &&
                (current.isAudio ||
                    (info?.offers(choice) ?? common.contains(choice)) ||
                    (info == null && current == choice)))
              Ticket(
                label: choice == Choice.best ? 'Mejor' : choice.label,
                detail:
                    '${choice == Choice.best ? _bestName() : _kind(choice)} · ${choice.isAudio ? choice.label : 'MP4'}',
                weight: _size(choice),
                share: _bytes(choice) == null
                    ? null
                    : _bytes(choice)! / largest,
                selected: current == choice,
                onTap: () => _choose(choice),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final audio = widget.state.choice.isAudio;
    final color = audio ? sky : amber;
    final running = widget.state.queue
        .any((item) => item.status == Status.running);
    final size = _size(widget.state.choice);
    final video = [
      _summary(info),
      const SizedBox(height: 12),
      ..._chosen(),
      TicketButton(
        label: size.isEmpty ? 'DESCARGAR' : 'DESCARGAR · $size',
        color: color,
        onTap: _add,
      ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
                if (extractUrls(_links.text).length == 1)
                  TextButton(
                      onPressed: _preview, child: const Text('Reintentar')),
              ],
            ),
          ),
      if (_needsSession)
        _sessionHelp(extractUrls(_links.text).single),
      const SizedBox(height: 12),
      Drawers(
        state: widget.state,
        playlist: _playlist,
        onPlaylist: (value) {
          _playlist = value;
          _reset();
        },
        from: _from,
        to: _to,
      ),
    ];
    final qualities = [
        Perforated(
          child: SegmentedButton<int>(
            expandedInsets: EdgeInsets.zero,
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: light ? ink : ivory,
              selectedForegroundColor: light ? amber : ink,
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7)),
            ),
            segments: const [
              ButtonSegment(value: 0, label: Text('VIDEO')),
              ButtonSegment(value: 1, label: Text('AUDIO')),
              ButtonSegment(value: 2, label: Text('FOTOS')),
            ],
            selected: {
              widget.state.choice == Choice.photos ? 2 : (audio ? 1 : 0)
            },
            onSelectionChanged: (value) {
              final state = widget.state;
              _choose([state.video, state.audio, Choice.photos][value.first]);
              _reset();
            },
          ),
        ),
      const SizedBox(height: 12),
      _board(_links.text.isEmpty && running),
    ];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (!widget.state.engineReady) ...[
          _engineTicket(),
          const SizedBox(height: 16),
        ],
        if (_copy != null && _copy != _usedCopy && _links.text.isEmpty) ...[
          NoticeTicket(
            title: 'TIENES UN ENLACE COPIADO',
            detail: 'Úsalo para verlo aquí y descargarlo.',
            action: 'USAR',
            onTap: _paste,
          ),
          const SizedBox(height: 16),
        ],
        LinkTicket(
          controller: _links,
          scanning: _loading,
          onChanged: (_) => _reset(),
          onPaste: _paste,
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Leyendo el enlace…'),
          ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, box) {
            Widget column(List<Widget> children) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                );
            if (box.maxWidth < 640) {
              return column(
                  [...qualities, const SizedBox(height: 16), ...video]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: column(video)),
                const SizedBox(width: 16),
                Expanded(child: column(qualities)),
              ],
            );
          },
        ),
      ],
    );
  }

  /// El resumen de lo marcado, impreso antes del botón.
  List<Widget> _chosen() {
    final state = widget.state;
    final names = [
      for (final extra in Extra.values)
        if (state.extras.contains(extra) && extra.appliesTo(state.choice))
          extra.label,
    ];
    if (names.isEmpty) return const [];
    return [
      Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: ivory,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text('TU BOLETO INCLUYE: ${names.join(', ')}',
            style: const TextStyle(color: ink)),
      ),
    ];
  }

  Widget _summary(MediaInfo? info) {
    Widget blank(Widget child) => ColoredBox(
          color: night,
          child: Center(child: child),
        );
    final icon = Glyph(Mark.video, color: gold, size: 40);
    final thumbnail = info?.thumbnail;
    final details = [
      if (info?.uploader != null) info!.uploader!,
      if (info != null && info.entries.isNotEmpty)
        '${_selected.length} de ${info.entries.length} videos',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (info == null)
                  blank(Text('Aquí aparecerá tu video',
                      style: TextStyle(color: cream)))
                else if (thumbnail == null)
                  blank(icon)
                else
                  Image.network(thumbnail,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => blank(icon)),
                if (info?.duration != null)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      color: night,
                      child: Text(formatTime(info!.duration!),
                          style: TextStyle(color: cream, fontSize: 12)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (info != null) ...[
          const SizedBox(height: 8),
          Text(info.title,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          if (details.isNotEmpty) Text(details),
        ],
        if (info != null && info.entries.isNotEmpty)
          SizedBox(
            height: 220,
            child: Material(
              color: Colors.transparent,
              child: ListView.builder(
                itemCount: info.entries.length,
                itemBuilder: (context, i) {
                  final entry = info.entries[i];
                  return CheckboxListTile(
                    dense: true,
                    title: Text(entry.title),
                    value: _selected.contains(entry.url),
                    onChanged: (value) => setState(() => value == true
                        ? _selected.add(entry.url)
                        : _selected.remove(entry.url)),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

