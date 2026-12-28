import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'pages.dart';

void main() => runApp(VertizApp(AppState(file: AppState.defaultFile())));

class VertizApp extends StatefulWidget {
  const VertizApp(this.state, {super.key});

  final AppState state;

  @override
  State<VertizApp> createState() => _VertizAppState();
}

class _VertizAppState extends State<VertizApp> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final pending = state.queue
            .where((item) =>
                item.status == Status.waiting || item.status == Status.running)
            .length;
        return MaterialApp(
          title: 'Vertiz',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorSchemeSeed: const Color(0xFF7F77DD),
            brightness: state.dark ? Brightness.dark : Brightness.light,
          ),
          home: Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _page,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (page) =>
                      setState(() => _page = page),
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.download),
                      label: Text('Descargar'),
                    ),
                    NavigationRailDestination(
                      icon: Badge(
                        isLabelVisible: pending > 0,
                        label: Text('$pending'),
                        child: const Icon(Icons.schedule),
                      ),
                      label: const Text('Cola'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.folder),
                      label: Text('Historial'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.settings),
                      label: Text('Ajustes'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: switch (_page) {
                    0 => DownloadPage(state,
                        onAdded: () => setState(() => _page = 1)),
                    1 => QueuePage(state),
                    2 => HistoryPage(state),
                    _ => SettingsPage(state),
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
