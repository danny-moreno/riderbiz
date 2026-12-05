import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/route_optimization/load_advice.dart';
import 'package:riderbiz_mobile/features/route_optimization/route_optimization_models.dart';

// Carga recomendada (Danny, 05-12-2026). Synthetic positions only.

const _point = RouteCoordinate(latitude: 42.8000, longitude: -1.6400);

Map<String, dynamic> _zone(String label, double y, List<String> areas) =>
    {'label': label, 'name': label, 'x': 0.1, 'y': y, 'w': 0.8, 'h': 0.2, 'areaIds': areas};

List<Map<String, dynamic>> _stops(String zone, double north, int n) => [
  for (var i = 0; i < n; i++)
    {'kind': 'delivery', 'zone': zone, 'lat': 42.8 + north + i * 0.0002, 'lon': -1.64},
];

void main() {
  test('load points: one per day, the first of the day, the last 5 days', () {
    var points = <Map<String, dynamic>>[];
    for (var d = 1; d <= 7; d++) {
      points = LoadAdvice.withPoint(points, const RouteCoordinate(latitude: 42.81234, longitude: -1.64567),
          DateTime(2026, 12, d, 6));
      points = LoadAdvice.withPoint(points, const RouteCoordinate(latitude: 43.0, longitude: -1.0),
          DateTime(2026, 12, d, 9));
    }
    expect(points.length, 5);
    expect(points.first['day'], '2026-12-03');
    expect(points.every((p) => p['lat'] == 42.812 && p['lon'] == -1.646), isTrue);
  });

  test('the usual point needs a workday before today', () {
    final today = DateTime(2026, 12, 6, 7);
    final first = LoadAdvice.withPoint([], _point, today);
    expect(LoadAdvice.usualPoint(first, today), isNull);
    final second = LoadAdvice.withPoint(first, _point, DateTime(2026, 12, 7, 7));
    expect(LoadAdvice.usualPoint(second, DateTime(2026, 12, 7, 8))!.latitude, 42.8);
  });

  test('far zone next to the doors: recommends swapping, with the saving', () {
    final zones = [_zone('A1', 0.7, ['far']), _zone('B2', 0.1, ['near']), _zone('C3', 0.4, ['none'])];
    final advice = LoadAdvice.analyse(zones: zones, point: _point,
        jobs: [..._stops('A1', 0.05, 4), ..._stops('B2', 0.005, 4)])!;
    expect(advice.saving.inMinutes, greaterThanOrEqualTo(10));
    expect(advice.first, 'B2');
    expect(advice.last, 'A1');
    expect(advice.moved, ['A1', 'B2']);
    final applied = advice.apply(zones);
    expect(applied.map((z) => z['areaIds']), [['near'], ['far'], ['none']]);
    // Labels, drawing and the zone without stops do not change.
    expect(applied.map((z) => z['label']), ['A1', 'B2', 'C3']);
    expect(applied.first['y'], 0.7);
  });

  test('already in delivery order, or no previous workday: no advice', () {
    final zones = [_zone('A1', 0.1, ['far']), _zone('B2', 0.7, ['near'])];
    final jobs = [..._stops('A1', 0.05, 4), ..._stops('B2', 0.005, 4)];
    expect(LoadAdvice.analyse(zones: zones, point: _point, jobs: jobs), isNull);
    expect(LoadAdvice.analyse(zones: zones.reversed.toList(), point: null, jobs: jobs), isNull);
  });

  test('little saving is not worth changing the van', () {
    final zones = [_zone('A1', 0.7, ['a']), _zone('B2', 0.1, ['b'])];
    expect(LoadAdvice.analyse(zones: zones, point: _point,
        jobs: [..._stops('A1', 0.004, 3), ..._stops('B2', 0.003, 3)]), isNull);
  });

  test('a zone without drawing: no advice', () {
    final zones = [_zone('A1', 0.7, ['a']), {'label': 'B2', 'areaIds': ['b']}];
    expect(LoadAdvice.analyse(zones: zones, point: _point,
        jobs: [..._stops('A1', 0.05, 3), ..._stops('B2', 0.005, 3)]), isNull);
  });

  test('shown at the close of the second workday, for the same van, until «Mantener actual»', () {
    final zones = [_zone('A1', 0.7, ['far']), _zone('B2', 0.1, ['near'])];
    final day2 = DateTime(2026, 12, 6, 7);
    final advice = LoadAdvice.analyse(zones: zones, point: _point, now: day2,
        jobs: [..._stops('A1', 0.05, 4), ..._stops('B2', 0.005, 4)])!;
    final stored = advice.toJson();
    final onlyToday = LoadAdvice.withPoint([], _point, day2);
    final twoDays = LoadAdvice.withPoint(LoadAdvice.withPoint([], _point, DateTime(2026, 12, 5, 7)), _point, day2);
    final close = DateTime(2026, 12, 6, 15);
    // First workday: nothing yet.
    expect(LoadAdvice.toShow(stored, zones, close, points: onlyToday), isNull);
    final shown = LoadAdvice.toShow(stored, zones, close, points: twoDays)!;
    expect(shown.saving, advice.saving);
    expect(shown.apply(zones).map((z) => z['areaIds']), [['near'], ['far']]);
    // Made another day, applied, or kept: not shown.
    expect(LoadAdvice.toShow(stored, zones, DateTime(2026, 12, 7, 15), points: twoDays), isNull);
    expect(LoadAdvice.toShow(stored, advice.apply(zones), close, points: twoDays), isNull);
    expect(LoadAdvice.toShow(stored, zones, close, points: twoDays, kept: advice.keptKey), isNull);
    // A zone added or a locality moved: recommended again at the next close.
    final changed = [...zones, _zone('C3', 0.4, ['new'])];
    final again = LoadAdvice.analyse(zones: changed, point: _point, now: day2,
        jobs: [..._stops('A1', 0.05, 4), ..._stops('B2', 0.005, 4)])!;
    expect(LoadAdvice.toShow(again.toJson(), changed, close, points: twoDays, kept: advice.keptKey), isNotNull);
    // Nothing about the stops is kept: labels, areas and minutes only.
    expect(stored.toString().contains('42.85'), isFalse);
  });
}
