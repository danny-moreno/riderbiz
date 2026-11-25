import '../simulation/simulation_app.dart';
import '../simulation/simulation_scope.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/local/riderbiz_database.dart';
import '../../theme/riderbiz_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../daily_session/synthetic_daily_session_service.dart';
import '../startup/riderbiz_startup_gate.dart';
import '../startup/native_build.dart';
import '../team/team_screen.dart';
import '../workspace/workspace_store.dart';
import 'riderbiz_onboarding.dart';
import 'native_access_screen.dart';
import 'riderbiz_bubble_frame.dart';

class RiderBizNativeApp extends StatefulWidget {
  const RiderBizNativeApp({
    required this.validationBuilder,
    required this.localReview,
    this.store,
    this.database,
    this.captureBuilder,
    super.key,
  });
  final WidgetBuilder validationBuilder;
  final WidgetBuilder? captureBuilder;
  final bool localReview;
  final WorkspaceStore? store;
  final RiderBizDatabase? database;
  @override
  State<RiderBizNativeApp> createState() => _RiderBizNativeAppState();
}

class _RiderBizNativeAppState extends State<RiderBizNativeApp> {
  late final _store = widget.store ?? WorkspaceStore();
  late final _db =
      widget.database ??
      RiderBizDatabase(name: SyntheticDailySessionService.databaseName);
  bool _ready = false, _unlocked = false;
  bool _simulationOpen = false;
  final _navigator = GlobalKey<NavigatorState>();
  String? _error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _ready = false;
    });
    try {
      await _store.load();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo recuperar la configuración local.');
      }
    }
  }

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    if (widget.database == null) unawaited(_db.close());
    super.dispose();
  }

  Widget _entry() {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              const SizedBox(height: 12),
              TextButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_store.setup['completed'] != true) {
      traceNativeStage('onboarding');
      return RiderBizOnboarding(
        store: _store,
        database: _db,
        localReview: widget.localReview,
        onCompleted: () => setState(() => _unlocked = true),
      );
    }
    if (!_unlocked) {
      traceNativeStage('access');
      // Identification screen: no RiderBiz bubble here (Danny, 23/11/2026);
      // it stays on every work screen. The dock registration hides the
      // frame's minimise button while this screen is shown.
      return RiderBizBubbleDock(child: NativeAccessScreen(
        localReview: widget.localReview,
        onReview: () => setState(() => _unlocked = true),
      ));
    }
    return RiderBizStartupGate(
      onRevealed: () => traceNativeStage('dashboard'),
      dashboardBuilder: (context, ready, failed) => DashboardScreen(
        database: _db,
        store: _store,
        captureBuilder: widget.captureBuilder,
        presentation: _store.setup['role'] == 'employee'
            ? AccountPresentation.employee
            : AccountPresentation.owner,
        validationBuilder: widget.validationBuilder,
        onInitialLoadReady: ready,
        onInitialLoadFailure: failed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _store,
    builder: (context, _) => MaterialApp(
      title: 'RiderBiz',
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
          open: (context) async {
            if (_simulationOpen) return;
            _simulationOpen = true;
            try {
              await Navigator.of(context, rootNavigator: true).push<void>(
                MaterialPageRoute(
                  builder: (_) =>
                      SimulationApp(initialAppearance: _store.appearance),
                ),
              );
            } finally {
              _simulationOpen = false;
            }
          },
          child: RiderBizBubbleFrame(navigator: _navigator, child: child!),
        ),
      ),
      home: _entry(),
    ),
  );
}
