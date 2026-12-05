import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';
import 'package:riderbiz_mobile/features/simulation/simulated_gps.dart';

void main() {
  const a = RouteCoordinate(latitude: 42.8100, longitude: -1.6400);
  const b = RouteCoordinate(latitude: 42.8100, longitude: -1.6380); // ~163 m east
  const c = RouteCoordinate(latitude: 42.8112, longitude: -1.6380); // ~133 m north

  test('RB-SIM-003: the van follows the streets at 30 km/h, brakes and stays at the stop', () {
    final road = RoadPath([a, b, c]);
    expect(road.length, closeTo(296, 3));
    final first = road.advance(1);
    expect(first.speed, closeTo(30 / 3.6, .01));
    expect(first.bearing, closeTo(90, 1)); // east, along the first street
    var last = first;
    var seconds = 1;
    while (!road.arrived && seconds < 200) {
      last = road.advance(1);
      seconds++;
      if (road.length - road.travelled < 10 && !road.arrived) {
        expect(last.speed, lessThan(10 / 3.6)); // under 10 km/h near the door
      }
    }
    expect(road.arrived, isTrue);
    expect(seconds, inInclusiveRange(36, 60)); // 296 m at 30 km/h, slower at the end
    // Waits at the stop until it is resolved.
    final waiting = road.advance(1);
    expect(waiting.speed, 0);
    expect(waiting.at.latitude, closeTo(c.latitude, 1e-6));
    expect(waiting.at.longitude, closeTo(c.longitude, 1e-6));
  });

  test('RB-SIM-003: the second street turns north; one point is a stop', () {
    final road = RoadPath([a, b, c]);
    for (var i = 0; i < 25; i++) {
      road.advance(1);
    }
    expect(road.advance(1).bearing, closeTo(0, 1));
    final still = RoadPath([a]);
    expect(still.arrived, isTrue);
    expect(still.advance(1).speed, 0);
  });

  test('RB-SIM-003: only test builds built with SIM_GPS move the GPS', () {
    expect(simulatedGpsBuild, isFalse);
    expect(SimulatedGpsStart.parse('started'), SimulatedGpsStart.started);
    expect(SimulatedGpsStart.parse('not_mock_app'), SimulatedGpsStart.notMockApp);
    expect(SimulatedGpsStart.parse(null), SimulatedGpsStart.unavailable);
  });
}
