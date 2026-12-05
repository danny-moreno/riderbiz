import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/route_optimization/zoned_route.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

// F6 (Danny, 05-12-2026): zone by zone of the van when it costs little more.
// Synthetic stops only.

const _start = RouteCoordinate(latitude: 42.8100, longitude: -1.6400);

Map<String, dynamic> _job(int id, String zone, double north) => {
  'id': id, 'kind': 'delivery', 'status': 'pending', 'fixture': true,
  'stop': 'S$id', 'zone': zone, 'address': 'Calle ficticia $id',
  'lat': 42.8100 + north, 'lon': -1.6400,
};

RouteMetrics _m(int minutes) => RouteMetrics(distanceMeters: minutes * 300,
    travelDuration: Duration(minutes: minutes), serviceDuration: Duration.zero, calculationDuration: Duration.zero);

/// The free order mixes zones; each calculation costs [perStop] per stop,
/// plus [mixed] when it holds more than one zone.
class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase database, {required this.mixed})
    : super(database: database, travel: (s, o, a, sv) async => _m(60));
  final int mixed;
  final calls = <List<String>>[];
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async {
    final ids = input.plan.stops.map((s) => s.id).toList();
    calls.add(ids);
    final free = ids.length == 4;
    return RouteCandidate(
      stopOrder: free ? ['S1', 'S3', 'S2', 'S4'] : ids,
      vehicleLegs: const [],
      metrics: _m(3 * ids.length + (free ? -mixed : 0)),
      explanation: const OptimizationExplanation(summary: 'Prueba'),
    );
  }
}

Future<NativeRouteProposal> _propose(RiderBizDatabase db, _Engine engine,
    List<Map<String, dynamic>> jobs) async {
  final store = WorkspaceStore(memoryOnly: true)
    ..setup = {'workRouteId': 'FLOW-ZONES', 'role': 'owner'}
    ..jobs = jobs;
  addTearDown(store.dispose);
  return engine.propose(store, _start, RouteOptimizationCancellationSignal());
}

void main() {
  test('worthIt: up to 5 min or 5 % more than the free order', () {
    expect(ZonedRoute.worthIt(_m(15), _m(10)), isTrue);
    expect(ZonedRoute.worthIt(_m(16), _m(10)), isFalse);
    expect(ZonedRoute.worthIt(_m(126), _m(120)), isTrue);
    expect(ZonedRoute.worthIt(_m(127), _m(120)), isFalse);
  });

  test('zone order is the shortest way through the zone centres', () {
    RouteCoordinate at(double n) => RouteCoordinate(latitude: 42.81 + n, longitude: -1.64);
    expect(ZonedRoute.zoneOrder(_start, {'C': at(0.003), 'A': at(0.009), 'B': at(0.001)}),
        ['B', 'C', 'A']);
  });

  test('little extra: the route goes zone by zone, each zone emptied before the next', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final engine = _Engine(db, mixed: 2);
    final p = await _propose(db, engine, [
      _job(1, 'a1', 0.001), _job(2, 'B2', 0.004), _job(3, 'A1', 0.002), _job(4, 'B2', 0.005)]);
    expect(p.zoning!.chosen, isTrue);
    expect(p.zoning!.zones, ['A1', 'B2']);
    expect(p.zoning!.extra, const Duration(minutes: 2));
    expect(p.snapshot.stopOrder, ['S1', 'S3', 'S2', 'S4']);
    expect(engine.calls.skip(1), [['S1', 'S3'], ['S2', 'S4']]);
  });

  test('too much extra: zones are mixed and the question says what zoning costs', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final p = await _propose(db, _Engine(db, mixed: 8), [
      _job(1, 'A1', 0.001), _job(2, 'B2', 0.004), _job(3, 'A1', 0.002), _job(4, 'B2', 0.005)]);
    expect(p.zoning!.chosen, isFalse);
    expect(p.zoning!.extra, const Duration(minutes: 8));
    expect(p.snapshot.stopOrder, ['S1', 'S3', 'S2', 'S4']);
  });

  test('a stop without zone or a single zone: no zoning', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final one = await _propose(db, _Engine(db, mixed: 0), [
      _job(1, 'A1', 0.001), _job(2, 'A1', 0.004), _job(3, 'A1', 0.002), _job(4, 'A1', 0.005)]);
    expect(one.zoning, isNull);
    final missing = await _propose(db, _Engine(db, mixed: 0), [
      _job(1, 'A1', 0.001), _job(2, 'B2', 0.004), _job(3, '', 0.002), _job(4, 'B2', 0.005)]);
    expect(missing.zoning, isNull);
  });
}
