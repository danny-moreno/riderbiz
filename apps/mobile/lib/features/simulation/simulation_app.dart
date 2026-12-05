import '../startup/riderbiz_startup_gate.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/local/riderbiz_database.dart';
import '../../theme/riderbiz_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../onboarding/riderbiz_onboarding.dart';
import '../team/team_screen.dart';
import '../workspace/workspace_store.dart';
import '../workspace/native_route_engine.dart';
import 'simulation_controls.dart';
import 'simulation_route_engine.dart';
import 'simulation_scope.dart';
import 'simulation_session.dart';

class SimulationApp extends StatefulWidget {
  const SimulationApp({
    this.store,
    this.database,
    this.initialAppearance = 'system',
    super.key,
  });
  final WorkspaceStore? store;
  final RiderBizDatabase? database;
  final String initialAppearance;
  @override
  State<SimulationApp> createState() => _SimulationAppState();
}

class _SimulationAppState extends State<SimulationApp> {
  late final _store = widget.store ?? WorkspaceStore(isSimulation: true);
  late final _database =
      widget.database ?? RiderBizDatabase(name: SimulationSession.databaseName);
  late final _session = SimulationSession(_store, _database);
  late final _engine = SimulationRouteEngine(database: _database);
  late final _liveEngine = NativeRouteEngine(database: _database, measureOrders: true);
  final _navigator = GlobalKey<NavigatorState>();
  bool _ready = false;
  bool _controlsOpen = false;
  bool _leaving = false;
  int _epoch = 0;
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _store.appearance = widget.initialAppearance;
      await _session.load();
      if (mounted) {
        setState(() {
          _ready = true;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo recuperar la simulación. Tus datos reales no se han modificado.',
        );
      }
    }
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await _store.flush();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _controls(BuildContext context) async {
    if (!_ready || _controlsOpen) return;
    _controlsOpen = true;
    try {
      final restartView = await _navigator.currentState!.push<bool>(
        MaterialPageRoute(
          builder: (_) => SimulationControls(session: _session),
        ),
      );
      if (!mounted) return;
      if (restartView == true) {
        _navigator.currentState!.popUntil((route) => route.isFirst);
      }
      setState(() => _epoch++);
    } finally {
      _controlsOpen = false;
    }
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    if (widget.database == null) unawaited(_database.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      if (_navigator.currentState?.canPop() == true) {
        await _navigator.currentState!.maybePop();
      } else if (_ready || _error != null) {
        await _leave();
      }
    },
    child: AnimatedBuilder(
      animation: _store,
      builder: (context, _) => MaterialApp(
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        theme: riderBizTheme(),
        darkTheme: riderBizTheme(brightness: Brightness.dark),
        themeMode: switch (_store.appearance) {
          'dark' => ThemeMode.dark,
          'light' => ThemeMode.light,
          _ => ThemeMode.system,
        },
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: _store.largeText
                ? MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1.2)
                : MediaQuery.textScalerOf(context),
            disableAnimations:
                _store.reduceMotion || MediaQuery.disableAnimationsOf(context),
          ),
          child: SimulationScope(
            active: true,
            open: _controls,
            child: Column(
              children: [
                Material(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 44,
                      child: Row(
                        children: [
                          const SizedBox(width: 12),
                          const Icon(Icons.science_outlined, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'MODO SIMULACIÓN · Datos ficticios',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Controles de simulación',
                            onPressed: _ready ? () => _controls(context) : null,
                            icon: const Icon(Icons.tune, size: 20),
                          ),
                          IconButton(
                            tooltip: 'Volver a mi cuenta',
                            onPressed: _ready || _error != null ? _leave : null,
                            icon: const Icon(Icons.exit_to_app, size: 20),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: child!,
                  ),
                ),
              ],
            ),
          ),
        ),
        home: !_ready
            ? Scaffold(
                body: Center(
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_error!),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Reintentar'),
                            ),
                          ],
                        ),
                ),
              )
            : _store.setup['completed'] != true
            ? RiderBizOnboarding(
                store: _store,
                database: _database,
                localReview: true,
                onCompleted: () => setState(() {}),
              )
            : RiderBizStartupGate(
                key: ValueKey('simulation-startup-${_store.setup['role']}'),
                dashboardBuilder: (_, ready, failed) => DashboardScreen(
                  key: ValueKey(
                    'simulation-dashboard-${_store.setup['role']}-$_epoch',
                  ),
                  onInitialLoadReady: ready,
                  onInitialLoadFailure: failed,
                  store: _store,
                  database: _database,
                  routeEngine: _store.setup['simulationRouting'] == 'vroom'
                      ? _liveEngine
                      : _engine,
                  presentation: _store.setup['role'] == 'employee'
                      ? AccountPresentation.employee
                      : AccountPresentation.owner,
                  validationBuilder: (_) => const SizedBox.shrink(),
                ),
              ),
      ),
    ),
  );
}
