import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/data/local/riderbiz_database.dart' show RiderBizDatabase;
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_port.dart';
import 'package:riderbiz_mobile/features/route_optimization/usual_order.dart';
import 'package:riderbiz_mobile/features/workspace/native_route_engine.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

// F5 «Mi orden habitual» (ADR-004 §6.1; Danny, 05-12-2026). Synthetic streets.

const _start = RouteCoordinate(latitude: 42.81, longitude: -1.64);
RouteCoordinate _at(double n) => RouteCoordinate(latitude: 42.81 + n, longitude: -1.64);

Map<String, dynamic> _job(int id, String street, double n, {String status = 'pending', int? minute}) => {
  'id': id, 'kind': 'delivery', 'status': status, 'stop': 'S$id', 'cp': '31001',
  'address': '$street ${id * 2}, 1ºA', 'coordinatesVerified': true, 'lat': _at(n).latitude, 'lon': _at(n).longitude,
  if (minute != null) 'completedAt': DateTime.utc(2026, 12, 5, 9, minute).toIso8601String(),
};

RouteMetrics _m(int minutes) => RouteMetrics(distanceMeters: minutes * 400,
    travelDuration: Duration(minutes: minutes), serviceDuration: Duration.zero,
    calculationDuration: Duration.zero);

class _Engine extends NativeRouteEngine {
  _Engine(RiderBizDatabase db) : super(database: db, travel: (s, o, a, sv) async => _m(30));
  @override
  Future<RouteCandidate> calculate(RouteOptimizationRequest input,
      RouteOptimizationCancellationSignal signal) async => RouteCandidate(
    stopOrder: input.plan.stops.map((s) => s.id).toList(), vehicleLegs: const [],
    metrics: _m(20), explanation: const OptimizationExplanation(summary: 'Prueba'));
}

void main() {
  test('the street keeps no portal, floor or name', () {
    expect(UsualOrder.streetOf({'cp': '31001', 'address': 'Calle Mayor 12, 3ºB'}), '31001|calle mayor');
    expect(UsualOrder.streetOf({'cp': '31001', 'address': 'Calle Mayor, nº 4'}), '31001|calle mayor');
    expect(UsualOrder.streetOf({'cp': '', 'address': 'Calle Mayor 4'}), isNull);
  });

  test('learned from the order delivered today; earlier streets keep theirs', () {
    final jobs = [
      _job(1, 'Calle C', 0.003, status: 'delivered', minute: 30),
      _job(2, 'Calle A', 0.001, status: 'delivered', minute: 10),
      _job(3, 'Calle B', 0.002, status: 'delivered', minute: 20),
      _job(4, 'Calle D', 0.004, status: 'absent'),
    ];
    expect(UsualOrder.learn(['31001|calle z', '31001|calle b'], jobs),
        ['31001|calle a', '31001|calle b', '31001|calle c', '31001|calle z']);
  });

  test('stops follow the usual streets; a new street goes where it adds least', () {
    final at = {'S1': _at(0.001), 'S2': _at(0.004), 'S3': _at(0.002), 'S4': _at(0.003)};
    final street = {'S1': '31001|a', 'S2': '31001|b', 'S3': '31001|c', 'S4': '31001|new'};
    // Usual: B first, then C, then A, even if it is not the shortest.
    expect(UsualOrder.order(_start, at, street, ['31001|b', '31001|c', '31001|a']),
        ['S4', 'S2', 'S3', 'S1']);
    // Fewer than half of the stops on known streets: no usual order.
    expect(UsualOrder.order(_start, at, street, ['31001|b']), isNull);
  });

  test('the engine offers the usual order with what optimising saves against it', () async {
    final db = RiderBizDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = WorkspaceStore(memoryOnly: true)
      ..setup = {'workRouteId': 'FLOW-USUAL', 'role': 'owner',
        'usualStreets': ['31001|calle b', '31001|calle a']}
      ..jobs = [_job(1, 'Calle A', 0.001), _job(2, 'Calle B', 0.003)];
    addTearDown(store.dispose);
    final p = await _Engine(db).propose(store, _start, RouteOptimizationCancellationSignal());
    expect(p.placed!.usual, isTrue);
    expect(p.placed!.order, ['S2', 'S1']);
    expect(p.placed!.metrics.travelDuration, const Duration(minutes: 30));
    final accepted = await p.placed!.accept(RouteOptimizationCancellationSignal());
    expect(accepted.stopOrder, ['S2', 'S1']);
  });
}
