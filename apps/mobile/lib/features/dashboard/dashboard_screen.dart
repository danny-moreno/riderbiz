import '../navigation_handoff/maps_overlay.dart';
import '../../theme/riderbiz_more_menu.dart';
import '../simulation/simulation_scope.dart';
import '../simulation/simulation_team.dart';
import '../simulation/simulation_session.dart';
import '../workspace/later_tariffs.dart';
import '../operator_settings/operator_rates_screen.dart';
import '../operator_settings/operator_area_screen.dart';
import '../workspace/workday_summary.dart';
import '../workspace/native_route_engine.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../theme/riderbiz_header.dart';

import '../../theme/riderbiz_truck_icon.dart';

import 'package:flutter/services.dart';

import '../../theme/riderbiz_logo.dart';

import '../../data/local/riderbiz_database.dart';
import '../../theme/riderbiz_theme.dart';
import '../../theme/riderbiz_palette.dart';
import '../account/account_administration_screen.dart';
import '../daily_session/synthetic_daily_session_service.dart';
import '../startup/pending_access_reminder.dart';
import '../startup/native_build.dart';
import '../team/team_screen.dart';
import '../workspace/workspace_components.dart';
import '../workspace/workspace_editors.dart';
import '../workspace/workspace_finance.dart';
import '../workspace/accounts_screen.dart';
import '../workspace/workspace_store.dart';
import '../workspace/vehicle_editor.dart';
import '../workspace/workday_screen.dart';
import '../workspace/workday_summary_screen.dart';
import '../onboarding/riderbiz_bubble_frame.dart';
import 'validation_dashboard_screen.dart';
import 'dashboard_shortcut_grid.dart';
import 'dashboard_work_actions.dart';
import 'dashboard_overview.dart';

/// Native approved workspace. Validation tooling is isolated from the home UI.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    required this.validationBuilder,
    this.database,
    this.store,
    this.captureBuilder,
    this.routeEngine,
    this.presentation = AccountPresentation.owner,
    this.onInitialLoadReady,
    this.onInitialLoadFailure,
    super.key,
  });
  final WidgetBuilder validationBuilder;
  final WidgetBuilder? captureBuilder;
  final NativeRouteEngine? routeEngine;
  final RiderBizDatabase? database;
  final WorkspaceStore? store;
  final AccountPresentation presentation;
  final VoidCallback? onInitialLoadReady, onInitialLoadFailure;
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final RiderBizDatabase _db =
      widget.database ??
      RiderBizDatabase(name: SyntheticDailySessionService.databaseName);
  late final WorkspaceStore _store = widget.store ?? WorkspaceStore();
  final MapsOverlay _mapsOverlay = PlatformMapsOverlay();
  WorkspaceFinance? _finance;
  List<String> _savedStops = const [];
  String? _error;
  bool _loaded = false, _reported = false;
  String _page = 'home';
  bool _workdayShowsRoute = false;

  String get _currentSection => _navigation.section == 'workday'
      ? (_workdayShowsRoute ? 'route' : 'deliveries')
      : _navigation.section ?? _page;
  final _workspaceNavigator = GlobalKey<NavigatorState>();
  final _workspaceUpdates = ValueNotifier<int>(0);
  late final _navigation = _WorkspaceNavigation(() {
    if (mounted) setState(() {});
  });
  bool _switchingSection = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  bool get _owner => widget.presentation == AccountPresentation.owner;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (!_loaded) {
        await _store.load();
        _loaded = true;
      }
      // Tariffs completed later price the services that had none (also after
      // returning from «Operadores y tarifas»), so «Cuentas» never warns about
      // services whose operator already has a tariff.
      if (!_store.isSimulation) {
        try {
          await applyLaterTariffs(_store, _db);
        } catch (_) {}
      }
      final result = await WorkspaceFinance.load(_db, _store, _month);
      List<String> order = const [];
      if (_store.shiftStarted && _pendingStops.isNotEmpty) {
        final engine = widget.routeEngine ?? NativeRouteEngine(database: _db, measureOrders: true);
        try {
          final saved = await engine.load(_store);
          if (saved != null && saved.routeId == engine.routeId(_store)) {
            order = saved.stopOrder;
          }
        } catch (_) {
          // Preparation exposes route recovery errors when opened.
        }
      }
      if (!mounted) return;
      setState(() {
        _savedStops = order;
        _finance = result;
        _error = null;
      });
      _workspaceUpdates.value++;
      if (!_reported) {
        _reported = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            traceNativeStage('dashboard_loaded');
            widget.onInitialLoadReady?.call();
          }
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudieron cargar tus datos guardados.');
      _workspaceUpdates.value++;
      if (!_reported) {
        _reported = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onInitialLoadFailure?.call();
        });
      }
    }
  }

  @override
  void dispose() {
    _workspaceUpdates.dispose();
    if (widget.database == null) unawaited(_db.close());
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  Future<void> _open(Widget child, {String? section}) async {
    final navigator = _workspaceNavigator.currentState;
    if (navigator == null) return;
    final route = MaterialPageRoute<void>(
      settings: RouteSettings(name: section),
      builder: (_) => child,
    );
    await navigator.push(route);
    // push() completes on pop, before the exit animation removes the page.
    // Refresh data after removal to avoid rebuilding two visible pages at once.
    await route.completed;
    if (mounted) await _load();
  }

  Future<void> _selectSection(String section) async {
    final navigator = _workspaceNavigator.currentState;
    if (navigator == null || _switchingSection) return;
    if (_currentSection == section) return;
    _switchingSection = true;
    try {
      while (mounted && navigator.canPop()) {
        final before = _navigation.top;
        // Read the duration while the route is still attached to its theme.
        final exitComplete = before is TransitionRoute<dynamic> &&
                before.reverseTransitionDuration != Duration.zero
            ? before.completed
            : null;
        if (!await navigator.maybePop() || identical(before, _navigation.top)) {
          return;
        }
        // Direct replacements continue in this frame so home cannot flash
        // between tabs. Animated routes still finish before another push.
        if (exitComplete != null) await exitComplete;
      }
      if (mounted) _go(section);
    } finally {
      _switchingSection = false;
    }
  }

  Future<void> _save(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) {
        _workspaceUpdates.value++;
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudieron guardar los cambios. Reintenta.'),
          ),
        );
      }
    }
  }

  void _go(String page, {bool resume = false}) {
    if (page == 'simulation') {
      final launcher = SimulationScope.maybeOf(context);
      if (launcher != null) launcher.open(context);
      return;
    }
    if (page == 'deliveries' || page == 'route' || page == 'scanner') {
      final showRoute = page == 'route' || resume;
      _workdayShowsRoute = showRoute;
      _open(
        WorkdayScreen(
          store: _store,
          database: _db,
          engine: widget.routeEngine,
          captureBuilder: widget.captureBuilder,
          initialReading: page == 'scanner',
          initialResume: showRoute,
          onRepartoChanged: (visible) {
            if (mounted) setState(() => _workdayShowsRoute = visible);
          },
        ),
        section: 'workday',
      );
      return;
    }
    if (page == 'vehicle') {
      _open(VehicleEditor(store: _store));
      return;
    }
    if (page == 'operators') {
      _open(OperatorRatesScreen(database: _db, store: _store));
      return;
    }
    if (page == 'zones') {
      unawaited(_openDeliveryArea());
      return;
    }

    if (!_owner && ['accounts', 'reports', 'team', 'layout'].contains(page)) {
      return;
    }
    if (page == 'profile') {
      _open(ProfileEditor(store: _store));
      return;
    }
    if (page == 'expense') {
      _open(ExpenseEditor(store: _store));
      return;
    }
    if (page == 'layout') {
      _open(DashboardEditor(store: _store));
      return;
    }
    if (page == 'admin') {
      _open(
        AccountAdministrationScreen(
          database: _db,
          store: _store,
          presentation: widget.presentation,
          simulationSession: _store.isSimulation
              ? SimulationSession(_store, _db)
              : null,
        ),
      );
      return;
    }
    if (page == 'feedback') {
      _open(SuggestionsScreen(store: _store));
      return;
    }
    if (page == 'join') {
      _open(
        _store.isSimulation
            ? SimulationTeamScreen(
                session: SimulationSession(_store, _db),
                presentation: AccountPresentation.employee,
              )
            : const TeamScreen(presentation: AccountPresentation.employee),
        section: 'join',
      );
      return;
    }
    if (page == 'team') {
      _open(
        _store.isSimulation
            ? SimulationTeamScreen(
                session: SimulationSession(_store, _db),
                presentation: AccountPresentation.owner,
                onAlerts: () => unawaited(_selectSection('alerts')),
              )
            : TeamScreen(presentation: AccountPresentation.owner, store: _store,
                onAlerts: () => unawaited(_selectSection('alerts'))),
        section: 'team',
      );
      return;
    }
    setState(() => _page = page);
    _workspaceUpdates.value++;
  }

  Widget _list(List<Widget> children) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(
      key: ValueKey('page-$_page'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      physics: const AlwaysScrollableScrollPhysics(),
      children: spaceWorkChildren(children),
    ),
  );
  Widget _metric(String label, String value) =>
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );
  int get _workTotal =>
      _store.jobs.isEmpty ? _finance!.packages.length : _store.jobs.length;
  int get _workCompleted => _store.jobs.isEmpty
      ? _finance!.completed
      : _store.jobs
            .where((j) => ['delivered', 'collected', deliveredAtPoint].contains(j['status']))
            .length;
  int get _workPending => _store.jobs.isEmpty
      ? _finance!.pending
      : _store.jobs.where(unresolvedJob).length;
  int get _workRescheduled =>
      _store.jobs.where((job) => job['status'] == 'rescheduled').length;

  Set<String> get _pendingStops => {
    for (final job in _store.jobs)
      if (job['status'] == 'pending' && job['stop'] is String)
        job['stop'] as String,
  };

  Widget _homeLink(BuildContext context, {
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    String? subtitle,
    Key? panelKey,
    bool chevron = true,
  }) => WorkPanel(
    panelKey: panelKey,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          RiderBizIcon(icon, size: 30, color: Theme.of(context).colorScheme.onSurface),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (chevron) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onSurface),
          ],
        ],
      ),
    ),
  );

  Widget _home(BuildContext context) {
    final colors = RiderBizColors.of(context);
    final pendingStops = _pendingStops;
    final routeReady =
        pendingStops.isNotEmpty &&
        _savedStops.toSet().containsAll(pendingStops);
    final nextId = routeReady
        ? _savedStops.where(pendingStops.contains).firstOrNull
        : null;
    final next = nextId == null
        ? null
        : _store.jobs
              .where(
                (job) => job['stop'] == nextId && job['status'] == 'pending',
              )
              .firstOrNull;
    final stops = <String, bool>{};
    for (final job in _store.jobs) {
      final id = job['stop'];
      if (id is String) {
        stops[id] =
            (stops[id] ?? true) &&
            ['delivered', 'collected', deliveredAtPoint].contains(job['status']);
      }
    }
    final completedStops = stops.values.where((complete) => complete).length;
    final delivered = _store.jobs
        .where((job) => job['status'] == 'delivered')
        .length;
    final collected = _store.jobs
        .where((job) => job['status'] == 'collected')
        .length;
    final dailyIncome = _finance!.recentDailyIncome;
    return _list([
      Column(
        key: const Key('approved-profile'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Tooltip(
              message: 'Personalizar perfil',
              child: InkWell(
                onTap: () => _go('profile'),
                borderRadius: BorderRadius.circular(60),
                child: WorkAvatar(
                  path: _store.photoPath,
                  size: MediaQuery.sizeOf(context).width <= 360 ? 96 : 104,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Al mando',
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              fontSize: 19.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(_store.name.isEmpty ? 'Hola.' : 'Hola, ${_store.name}.'),
          const SizedBox(height: 12),
        ],
      ),
      WorkPanel(
        panelKey: const Key('approved-shift'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            workHeading(
              _store.workdayClosed
                  ? 'Jornada cerrada'
                  : routeReady
                  ? 'Ruta activa'
                  : _store.shiftStarted
                  ? 'Ruta por preparar'
                  : 'Inicia tu jornada',
              icon: Icons.route_outlined,
            ),
            if (_store.workdayClosed)
              DashboardRouteButton(
                label: 'Ver cierre de jornada',
                onPressed: () => _go('route'),
              )
            else if (!_store.shiftStarted)
              DashboardRouteButton(
                label: 'Iniciar jornada',
                onPressed: () => _save(_store.startShift),
              )
            else ...[
              if (stops.isNotEmpty) ...[
                Text('$completedStops de ${stops.length} paradas'),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: completedStops / stops.length,
                  color: colors.routeProgress,
                  backgroundColor: colors.routeTrack,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 14),
              ],
              DashboardRouteButton(
                label: routeReady ? 'Continuar ruta' : 'Preparar ruta',
                onPressed: () => _go('deliveries', resume: routeReady),
              ),
            ],
          ],
        ),
      ),
      if (_store.shiftStarted || _store.workdayClosed) ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DashboardStatus(
                label: 'Entregadas',
                value: delivered,
                icon: Icons.check_circle_outline,
                color: colors.delivered,
              ),
              const SizedBox(width: 8),
              DashboardStatus(
                label: 'Pendientes',
                value: _workPending,
                icon: Icons.schedule_outlined,
                color: colors.pending,
              ),
              const SizedBox(width: 8),
              DashboardStatus(
                label: 'Otro día',
                value: _workRescheduled,
                icon: Icons.calendar_today_outlined,
                color: colors.rescheduled,
              ),
            ],
          ),
        ),
        if (collected > 0) ...[
          Text('Recogidas realizadas: $collected'),
          const SizedBox(height: 12),
        ],
        if (!_store.workdayClosed)
          WorkPanel(
            panelKey: const Key('dashboard-next-stop'),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      workHeading(
                        'Próxima parada',
                        icon: Icons.location_on_outlined,
                      ),
                      Text(
                        next == null
                            ? pendingStops.isEmpty
                                  ? 'Sin paradas pendientes'
                                  : 'Prepara la ruta para ver el orden de las paradas.'
                            : [next['address'], next['locality']]
                                  .whereType<String>()
                                  .where((part) => part.trim().isNotEmpty)
                                  .join(' · '),
                      ),
                    ],
                  ),
                ),
                if (next != null) ...[
                  const SizedBox(width: 12),
                  DashboardStopPreview(
                    jobs: _store.jobs,
                    stopOrder: _savedStops.where(pendingStops.contains),
                  ),
                ],
              ],
            ),
          ),
      ],
      if (!_store.workdayClosed) ...[
        DashboardScannerButton(onPressed: () => _go('scanner')),
        const SizedBox(height: 14),
      ],
      if (_owner && _store.modules.contains('accounts'))
        WorkPanel(
          panelKey: const Key('module-accounts'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              workHeading('Resumen económico', icon: Icons.toll_outlined),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Ingresos del día'),
                        Text(
                          euro(dailyIncome.lastOrNull ?? 0),
                          key: const Key('balance-value'),
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(
                                color: colors.finance,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (dailyIncome.any((amount) => amount > 0))
                    DashboardIncomeTrend(amounts: dailyIncome),
                ],
              ),
              if (_finance!.todayUnpriced > 0)
                workNote(
                  '${_finance!.todayUnpriced} servicios pendientes de valorar.',
                ),
            ],
          ),
        ),
      if (_owner)
        WorkPanel(
          panelKey: const Key('dashboard-accounts-entry'),
          child: workEntry(
            'Cuentas',
            Icons.receipt_long_outlined,
            () => _go('accounts'),
            subtitle: 'Ingresos, gastos y facturación',
          ),
        ),
      for (final module
          in _owner ? _store.modules : ['quick', 'summary', 'expenses'])
        if (module == 'quick') ...[
          WorkPanel(
            panelKey: const Key('module-quick'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                workHeading('A mano, en tu jornada'),
                DashboardShortcutGrid(
                  shortcuts: [
                    for (final id
                        in _owner
                            ? _store.shortcuts
                            : WorkspaceStore.defaultShortcuts)
                      DashboardShortcut(id, switch (id) {
                        'scanner' => 'Escáner',
                        'deliveries' => 'Jornada',
                        _ => shortcutLabels[id]!,
                      }, _icon(id)),
                  ],
                  onSelected: _go,
                ),
              ],
            ),
          ),
          // Direct access to the operators and their tariffs, right under
          // «A mano, en tu jornada» (Danny, 23/11/2026).
          if (_owner)
            _homeLink(context,
              panelKey: const Key('module-operators'),
              title: 'Operadores y tarifas',
              subtitle: 'Precios de entrega y recogida',
              icon: Icons.local_shipping_outlined,
              onTap: () => _go('operators'),
            ),
          if (_owner)
            _homeLink(context,
              panelKey: const Key('module-zones'),
              title: 'Zona de reparto',
              subtitle: 'Elegir en el mapa',
              icon: Icons.map_outlined,
              onTap: () => _go('zones'),
            ),
        ]
        else if (module == 'reports')
          _homeLink(context,
            panelKey: const Key('module-reports'),
            title: 'Informes fiscales',
            subtitle: 'Revisar informe',
            icon: Icons.bar_chart_outlined,
            onTap: () => _go('reports'),
          )
        else if (module == 'team')
          _homeLink(context,
            panelKey: const Key('module-team'),
            title: 'Rendimiento del equipo',
            subtitle: 'Ver equipo',
            icon: Icons.groups_outlined,
            onTap: () => _go('team'),
          )
        else if (module == 'summary')
          WorkPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                workHeading('Resumen para tu autónomo'),
                Text(
                  '${_finance!.completed} servicios completados · ${euro(_finance!.spending)} en gastos propios',
                ),
                workEntry(
                  'Revisar resumen',
                  Icons.summarize_outlined,
                  () => _go('summary'),
                ),
              ],
            ),
          )
        else if (module == 'expenses')
          WorkPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                workHeading('Tus gastos de trabajo'),
                BalanceBars(
                  income: List.filled(5, 0),
                  expenses: _finance!.expenseWeeks,
                  employee: true,
                ),
                workEntry(
                  'Ver mis gastos',
                  Icons.receipt_long_outlined,
                  () => _go('expenses'),
                ),
              ],
            ),
          ),
      if (_owner)
        _homeLink(context,
          panelKey: const Key('dashboard-customize-entry'),
          title: 'Personalizar mi inicio',
          icon: Icons.settings_outlined,
          onTap: () => _go('layout'),
          chevron: false,
        ),
    ]);
  }

  /// «Zona de reparto» from the home (Danny, 30/11/2026): the map of the
  /// operator; with several operators, the rider picks one first.
  Future<void> _openDeliveryArea() async {
    final operators = await (_db.select(_db.logisticsOperators)
          ..where((row) => row.isActive.equals(true)))
        .get();
    if (!mounted) return;
    if (operators.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Añade primero un operador en Operadores y tarifas.')));
      return;
    }
    final name = operators.length == 1
        ? operators.single.name
        : await showModalBottomSheet<String>(
            context: context,
            builder: (sheet) => SafeArea(child: ListView(shrinkWrap: true, children: [
              const ListTile(title: Text('Zona de reparto de…')),
              for (final o in operators)
                ListTile(
                  key: ValueKey('zones-operator-${o.id}'),
                  leading: const Icon(Icons.local_shipping_outlined),
                  title: Text(o.name),
                  onTap: () => Navigator.pop(sheet, o.name),
                ),
            ])),
          );
    if (name == null || !mounted) return;
    _open(OperatorAreaScreen(operatorName: name));
  }

  static IconData _icon(String id) => switch (id) {
    'zones' => Icons.map_outlined,
    'scanner' => Icons.crop_free,
    'deliveries' => Icons.calendar_today_outlined,
    'expense' => Icons.add_card_outlined,
    'vehicle' => Icons.airport_shuttle_outlined,
    'profile' => Icons.person_outline,
    'admin' => Icons.manage_accounts_outlined,
    'accounts' => Icons.receipt_long_outlined,
    'reports' => Icons.description_outlined,
    'team' => Icons.groups_outlined,
    _ => Icons.notifications_outlined,
  };
  Widget _period() => Row(
    children: [
      IconButton(
        tooltip: 'Mes anterior',
        onPressed: () {
          setState(() => _month = DateTime(_month.year, _month.month - 1));
          _load();
        },
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Text(
          '${_month.month.toString().padLeft(2, '0')} / ${_month.year}',
          textAlign: TextAlign.center,
        ),
      ),
      IconButton(
        tooltip: 'Mes siguiente',
        onPressed: () {
          setState(() => _month = DateTime(_month.year, _month.month + 1));
          _load();
        },
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
  Widget _accounts(BuildContext context) => AccountsScreen(
    embedded: false,
    store: _store,
    employee: !_owner,
    onAddExpense: () => _go('expense'),
    onReports: (date) {
      setState(() => _month = DateTime(date.year, date.month));
      unawaited(_load().then((_) {
        if (mounted) _go(_owner ? 'reports' : 'summary');
      }));
    },
    onHistory: () => _open(WorkdayHistoryScreen(
      closures: _store.workdayClosures, employee: !_owner)),
  );
  Widget _reports() => _list([
    workHeading(_owner ? 'Informes fiscales' : 'Resumen de trabajo'),
    Text(
      _owner
          ? 'Tu contabilidad, preparada para revisar.'
          : 'Tu actividad, lista para compartir con tu autónomo.',
    ),
    _period(),
    if (_store.workdayClosures.isNotEmpty) ...[
      workHeading('Cierres de jornada guardados'),
      for (final closure
          in _store.workdayClosures
              .where((c) {
                final date = DateTime.parse(c['closedAt'] as String).toLocal();
                return date.year == _month.year && date.month == _month.month;
              })
              .toList()
              .reversed)
        ListTile(
          leading: const Icon(Icons.fact_check_outlined),
          title: Text(
            'Jornada del ${dayLabel(DateTime.parse(closure['closedAt'] as String).toLocal())}',
          ),
          subtitle: Text(
            '${closure['delivered']} entregas · ${closure['collected']} recogidas efectuadas',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              _open(WorkdaySummaryScreen(summary: closure, employee: !_owner,
                history: _store.workdayClosures,
                onFixUnpriced: (reportContext) => fixUnpricedFromReport(reportContext, _store, _db,
                    closure['id'] as String, replaceReport: true))),
        ),
    ],
    WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          workHeading('Resumen del periodo'),
          if (_owner)
            Text('Ingresos registrados${_finance!.vatRate != null ? ' sin IVA' : ''} en EUR: ${euro(_finance!.income)}'),
          Text('Gastos registrados${_finance!.vatRate != null ? ' sin IVA' : ''}: ${euro(_finance!.spending)}'),
          if (!_owner)
            Text(
              'Servicios completados en la carga guardada: ${_finance!.completed}',
            ),
          // Origin printed with the last-mile operator this month; counts only.
          for (final entry in WorkdaySummary.viaCounts([
            for (final c in _store.workdayClosures)
              if (DateTime.parse(c['closedAt'] as String).toLocal().year == _month.year &&
                  DateTime.parse(c['closedAt'] as String).toLocal().month == _month.month)
                ...(c['jobs'] as List? ?? const []),
          ]).entries)
            Text('${entry.key}: ${entry.value} ${entry.value == 1 ? 'paquete' : 'paquetes'}'),
          if (_owner && _finance!.unpriced > 0)
            Text(
              '${_finance!.unpriced} entregas requieren completar su importe.',
            ),
          workNote(
            _owner
                ? 'Documentación de apoyo. El IVA es una estimación; RiderBiz no presenta impuestos ni calcula IRPF. Los justificantes y la deducibilidad requieren revisión.'
                : 'El envío al autónomo requiere la conexión del servicio de cuentas. Puedes copiar tu resumen local.',
          ),
        ],
      ),
    ),
    if (_owner) ...[
      workHeading('Ingresos por operador'),
      if (_finance!.report.lines.isEmpty)
        const WorkPanel(
          child: Text(
            'No hay entregas con tarifa contabilizada en este periodo.',
          ),
        ),
      for (final line in _finance!.report.lines)
        WorkPanel(
          child: Text(
            '${line.operatorName}\n${line.deliveredCount} entregas · '
            '${line.currency == 'EUR' ? euro(line.totalMinor) : '${line.totalMinor / 100} ${line.currency}'} · tarifa v${line.tariffVersion}',
          ),
        ),
    ],
    FilledButton.icon(
      onPressed: () async {
        await Clipboard.setData(
          ClipboardData(text: _finance!.csv(employee: !_owner)),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Resumen copiado en formato CSV.')),
          );
        }
      },
      icon: const Icon(Icons.copy_outlined),
      label: const Text('Copiar resumen CSV'),
    ),
  ]);
  Widget _more() => _list([
    if (!_owner)
      WorkPanel(
        child: Column(
          children: [
            workEntry(
              'Gastos',
              Icons.receipt_long_outlined,
              () => _go('expenses'),
            ),
            workEntry(
              'Resumen',
              Icons.summarize_outlined,
              () => _go('summary'),
            ),
          ],
        ),
      ),
    const Text(
      'Interfaz nativa $nativeBuildRevision',
      style: TextStyle(fontSize: 11),
    ),
    workHeading('Más'),
    WorkPanel(
      child: Column(
        children: [
          WorkAvatar(path: _store.photoPath),
          const SizedBox(height: 12),
          Text(_store.name.isEmpty ? 'Tu perfil' : _store.name),
          workEntry(
            'Personalizar perfil',
            Icons.person_outline,
            () => _go('profile'),
          ),
        ],
      ),
    ),
    WorkPanel(
      child: Column(
        children: [
          workEntry(
            'Configuración de la app',
            Icons.settings_outlined,
            () => _go('settings'),
            subtitle: 'Apariencia, accesibilidad y preferencias.',
          ),
          workEntry(
            'Administrar cuenta',
            Icons.manage_accounts_outlined,
            () => _go('admin'),
            subtitle: 'Operadores, tarifas y acceso.',
          ),
          if (!_owner)
            workEntry('Unirse al equipo', Icons.qr_code, () => _go('join')),
          workEntry(
            '¿Cómo podemos mejorar?',
            Icons.rate_review_outlined,
            () => _go('feedback'),
          ),
          workEntry(
            'Distribución de la furgoneta',
            Icons.airport_shuttle_outlined,
            () => _go('vehicle'),
          ),
        ],
      ),
    ),
    if (!_store.isSimulation) const PendingAccessReminder(),
    if (SimulationScope.maybeOf(context) != null)
      WorkPanel(
        child: workEntry(
          _store.isSimulation
              ? 'Control de simulación'
              : 'Abrir modo simulación',
          Icons.science_outlined,
          () => _go('simulation'),
          subtitle: 'Progreso y datos de prueba separados de tu cuenta.',
        ),
      ),
    if (!_store.isSimulation)
      WorkPanel(
        child: workEntry(
          'Herramientas de validación',
          Icons.science_outlined,
          () => _open(
            ValidationDashboardScreen(
              database: _db,
              validationBuilder: widget.validationBuilder,
            ),
          ),
          subtitle: 'Pruebas técnicas separadas de tu espacio de trabajo.',
        ),
      ),
  ]);
  Widget _settings() => _list([
    workHeading('Configuración de la app'),
    if (_owner)
      WorkPanel(
        child: workEntry(
          'Personalizar Dashboard',
          Icons.dashboard_customize_outlined,
          () => _go('layout'),
        ),
      ),
    WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          workHeading('Apariencia y accesibilidad'),
          DropdownButtonFormField<String>(
            initialValue: _store.appearance,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Apariencia'),
            items: const [
              DropdownMenuItem(
                value: 'system',
                child: Text('Según el dispositivo'),
              ),
              DropdownMenuItem(value: 'light', child: Text('Clara')),
              DropdownMenuItem(value: 'dark', child: Text('Oscura')),
            ],
            onChanged: (v) => _save(() => _store.savePreferences(theme: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Texto grande'),
            value: _store.largeText,
            onChanged: (v) => _save(() => _store.savePreferences(text: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Reducir animaciones'),
            value: _store.reduceMotion,
            onChanged: (v) => _save(() => _store.savePreferences(motion: v)),
          ),
        ],
      ),
    ),
    WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          workHeading('Preferencias de lectura'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Iluminación automática'),
            value: _store.autoLight,
            onChanged: (v) => _save(() => _store.savePreferences(light: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sonido'),
            value: _store.sound,
            onChanged: (v) => _save(() => _store.savePreferences(audio: v)),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Vibración'),
            value: _store.haptic,
            onChanged: (v) => _save(() => _store.savePreferences(vibration: v)),
          ),
          workNote(
            'Estas preferencias se aplican al abrir el lector integrado.',
          ),
        ],
      ),
    ),
    // RB-NAV-003 (diseño aprobado por Danny, 05-12-2026): the navigator of
    // «Empezar reparto» and, on Android, the card over it (RB-NAV-002).
    WorkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          workHeading('Reparto'),
          const SizedBox(height: 4),
          const Text('Navegador', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              key: const Key('settings-navigator'),
              segments: const [
                ButtonSegment(value: 'google_maps', label: Text('Google Maps'),
                    icon: Icon(Icons.map_outlined)),
                ButtonSegment(value: 'waze', label: Text('Waze'),
                    icon: Icon(Icons.navigation_outlined)),
              ],
              selected: {_store.navigator},
              onSelectionChanged: (v) => _save(() => _store.savePreferences(navigatorApp: v.first)),
            ),
          ),
          const SizedBox(height: 6),
          workNote(_store.navigator == 'waze'
              ? '«Empezar reparto» abre Waze. Si no está instalado, Google Maps.'
              : '«Empezar reparto» abre Google Maps. Si no está instalado, Waze.'),
          if (_mapsOverlay.supported)
            SwitchListTile(
              key: const Key('settings-maps-overlay'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Avisos encima del navegador'),
              subtitle: const Text('Tarjeta al llegar a la parada. Sin calles ni destinatarios.'),
              value: _store.mapsOverlay == 'on',
              onChanged: (v) => _save(() async {
                await _store.savePreferences(overlay: v ? 'on' : 'off');
                if (v && !await _mapsOverlay.canDraw()) await _mapsOverlay.openSettings();
              }),
            ),
        ],
      ),
    ),
    workEntry(
      'Contraseña y huella digital',
      Icons.fingerprint,
      () => _go('admin'),
    ),
  ]);
  Widget _work() => _list([
    workHeading('Preparación de jornada'),
    const Text('Encuentra cada paquete. Aprovecha cada minuto.'),
    const SizedBox(height: 16),
    WorkPanel(
      child: Column(
        children: [
          Row(
            children: [
              _metric('Registrados', '$_workTotal'),
              _metric('Completados', '$_workCompleted'),
              _metric('Pendientes', '$_workPending'),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _go('scanner'),
            icon: const Icon(Icons.document_scanner_outlined),
            label: const Text('Lectura de paquetes'),
          ),
        ],
      ),
    ),
    if (_finance!.packages.isEmpty)
      const WorkPanel(
        child: Text(
          'Tu carga está vacía. No se añaden paquetes de ejemplo al abrir RiderBiz.',
        ),
      ),
    if (_finance!.packages.isNotEmpty)
      workNote(
        'Carga local guardada. Las direcciones y el GPS requieren la integración del lector y del reparto.',
      ),
    for (final p in _finance!.packages)
      ListTile(
        title: Text(p.externalReference ?? p.id),
        leading: Icon(
          p.status == 'delivered'
              ? Icons.check_circle_outline
              : Icons.inventory_2_outlined,
        ),
        subtitle: Text(
          p.status == 'delivered'
              ? 'Entregado'
              : p.status == 'failed'
              ? 'No entregado'
              : 'Pendiente',
        ),
      ),
  ]);
  Widget _other() => _list([
    workHeading(_page == 'vehicle' ? 'Tu furgoneta' : 'Tus avisos'),
    if (_page == 'vehicle')
      const WorkPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RiderBizIcon(Icons.airport_shuttle_outlined, size: 64),
            Text('Tu plano de carga'),
            Text(
              'El plano personalizado del paso 8 todavía debe importarse desde la configuración local. No se reemplaza por una distribución ficticia.',
            ),
          ],
        ),
      )
    else
      WorkPanel(
        child: Text(
          _finance!.unpriced > 0
              ? 'Revisa ${_finance!.unpriced} entregas sin importes completos.'
              : 'No hay avisos contables en el periodo seleccionado.',
        ),
      ),
  ]);
  @override
  Widget build(BuildContext context) {
    final brightness = _store.appearance == 'system'
        ? MediaQuery.platformBrightnessOf(context)
        : _store.appearance == 'dark'
        ? Brightness.dark
        : Brightness.light;
    final destinations = [
      'home',
      'deliveries',
      'route',
      _owner ? 'team' : 'join',
      'more',
    ];
    final index = destinations.indexOf(_currentSection);
    return Theme(
      data: riderBizTheme(brightness: brightness),
      child: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: _store.largeText
                ? MediaQuery.textScalerOf(context).clamp(minScaleFactor: 1.2)
                : MediaQuery.textScalerOf(context),
            disableAnimations:
                _store.reduceMotion || MediaQuery.disableAnimationsOf(context),
          ),
          child: RiderBizWorkspaceActions(
            onSettings: () => _selectSection('settings'),
            onSection: (section) => _selectSection(section),
            child: Scaffold(
            extendBody: _currentSection == 'route' && RiderBizBubbleDock.overlapOf(context) > 0,
            body: RiderBizBubbleBackdrop(
              enabled: _currentSection == 'route',
              child: NavigatorPopHandler<Object?>(
              onPopWithResult: (result) {
                _workspaceNavigator.currentState?.maybePop(result);
              },
              child: Navigator(
                key: _workspaceNavigator,
                observers: [_navigation],
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => ValueListenableBuilder<int>(
                    valueListenable: _workspaceUpdates,
                    builder: (context, _, _) => _workspacePage(context),
                  ),
                ),
              ),
            ),
            ),
            bottomNavigationBar: DashboardNavigation(
              key: const Key('dashboard-bottom-navigation'),
              selectedIndex: index < 0
                  ? (_currentSection == 'accounts' ? 0 : -1)
                  : index,
              onSelected: (i) => _selectSection(destinations[i]),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: 'Inicio',
                ),
                const NavigationDestination(
                  icon: DashboardNavIcon(DashboardGlyph.workday),
                  selectedIcon: DashboardNavIcon(DashboardGlyph.workday, selected: true),
                  label: 'Jornada',
                ),
                const NavigationDestination(
                  icon: DashboardNavIcon(DashboardGlyph.route),
                  selectedIcon: DashboardNavIcon(DashboardGlyph.route, selected: true),
                  label: 'Reparto',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.people_outline),
                  selectedIcon: Icon(Icons.people),
                  label: 'Equipo',
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _workspacePage(BuildContext context) {
    return Scaffold(
      key: const Key('riderbiz-approved-workspace'),
      appBar: ['accounts', 'expenses'].contains(_page) ? null : AppBar(toolbarHeight: RiderBizHeader.toolbarHeight(context),
        flexibleSpace: const bool.fromEnvironment('LOCAL_UI_REVIEW')
            ? const IgnorePointer(
                child: SafeArea(
                  bottom: false,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 16, bottom: 2),
                      child: Text(
                        'Revisión $nativeBuildRevision',
                        key: Key('native-build-label'),
                        style: TextStyle(fontSize: 8, height: 1),
                      ),
                    ),
                  ),
                ),
              )
            : null,
        title: RiderBizHeaderLogo(backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        ),
        actions: [
          IconButton(
            tooltip: 'Avisos',
            onPressed: () => _go('alerts'),
            icon: const Icon(Icons.notifications_outlined),
          ),
          RiderBizMoreMenu(items: [
            if (_page == 'home')
              for (final entry in <String, String>{
                'admin': 'Administrar cuenta', 'vehicle': 'Furgoneta',
                if (_owner) 'accounts': 'Cuentas',
                if (_owner) 'reports': 'Informes',
                'join': 'Vincular cuenta',
                if (!_owner) 'expenses': 'Gastos',
                if (!_owner) 'summary': 'Resumen',
              }.entries)
                if (!_store.shortcuts.contains(entry.key) &&
                    !_store.modules.contains(entry.key))
                  PopupMenuItem(value: () => _go(entry.key), child: Text(entry.value)),
            if (_page == 'home' && _owner)
              PopupMenuItem(value: () => _go('layout'),
                child: const Text('Personalizar Dashboard')),
            if (_page != 'home')
              PopupMenuItem(value: () => _go('profile'),
                child: const Text('Personalizar perfil')),
            if (_page == 'home' && !_store.shortcuts.contains('feedback'))
              PopupMenuItem(value: () => _go('feedback'),
                child: const Text('Enviar sugerencia')),
          ]),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(
                        onPressed: _load,
                        child: const Text('Reintentar carga'),
                      ),
                    ],
                  ),
                )
              : _finance == null
              ? const Center(child: CircularProgressIndicator())
              : switch (_page) {
                  'home' => _home(context),
                  'accounts' || 'expenses' => _accounts(context),
                  'reports' || 'summary' => _reports(),
                  'more' => _more(),
                  'settings' => _settings(),
                  'deliveries' => _work(),
                  _ => _other(),
                },
        ),
      ),
    );
  }
}

class _WorkspaceNavigation extends NavigatorObserver {
  _WorkspaceNavigation(this.onSectionChanged);

  final VoidCallback onSectionChanged;
  final _sections = <Route<dynamic>, String?>{};
  Route<dynamic>? top;
  String? get section => _sections[top];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _sections[route] = previousRoute == null
        ? null
        : route.settings.name ?? _sections[previousRoute];
    _setTop(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _setTop(previousRoute);
    _sections.remove(route);
  }

  void _setTop(Route<dynamic>? route) {
    final previous = section;
    top = route;
    if (section != previous) onSectionChanged();
  }
}
