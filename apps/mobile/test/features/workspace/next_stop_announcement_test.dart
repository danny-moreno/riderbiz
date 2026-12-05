// RB-RUTA-041 (approved by Danny, 03/12/2026): the next stop is said when the
// van moves off, without a touch, and never with the address or the name.
import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/load_announcement.dart' show RiderVoice;
import 'package:riderbiz_mobile/features/workspace/next_stop_announcement.dart';
import 'package:riderbiz_mobile/features/workspace/next_stop_sheet.dart';
import 'package:riderbiz_mobile/features/workspace/stop_code.dart';

Map<String, dynamic> _job(int piece, {String kind = 'delivery', List<String>? tags, String? text}) => {
  'id': piece, 'kind': kind, 'status': 'pending', 'stop': 'S1',
  'address': 'Calle Ulzama 23', stopCodeKey: 'A-01', stopPieceKey: piece,
  'observationTags': ?tags,
  if (text != null) ...{'observations': text, 'observationsEnabled': true},
};

void main() {
  test('Danny\'s phrase: stop, packages and what was noted', () {
    final said = nextStopAnnouncement([_job(1, tags: ['bulky']), _job(2), _job(3)]);
    expect(said, 'En la próxima parada, á 1, tienes 3 entregas. Uno es voluminoso.');
    expect(said, isNot(contains('Ulzama')));
    expect(nextStopAnnouncement([_job(1, text: 'Caja larga'), _job(2)], arrived: true),
        'Has llegado. En esta parada, á 1, tienes 2 entregas. Observación: Caja larga.');
  });

  test('deliveries and pickups, several tags, one package, free text', () {
    expect(nextStopAnnouncement([_job(1), _job(2, kind: 'pickup')]),
        'En la próxima parada, á 1, tienes 1 entrega y 1 recogida.');
    expect(nextStopAnnouncement([_job(1, tags: ['bulky', 'fragile']), _job(2, tags: ['bulky'])]),
        'En la próxima parada, á 1, tienes 2 entregas. 2 son voluminosos. Uno es frágil.');
    expect(nextStopAnnouncement([_job(1, tags: ['envelope'])]),
        'En la próxima parada, á 1, tienes 1 entrega. Es un sobre.');
    expect(nextStopAnnouncement([_job(1, text: 'Caja larga')]),
        'En la próxima parada, á 1, tienes 1 entrega. Observación: Caja larga.');
    // A text that could hold a phone is never said.
    expect(nextStopAnnouncement([_job(1, text: 'tel 600123456')]),
        'En la próxima parada, á 1, tienes 1 entrega. Tiene una observación.');
  });

  test('the card writes what the voice says', () {
    expect(NextStopSummary.operationFor([_job(1, tags: ['bulky']), _job(2)]), contains('· 1 voluminoso'));
  });

  group('moving off', () {
    final t0 = DateTime(2026, 12, 3, 10);
    test('over 10 km/h for 3 seconds, once per stop', () {
      final watch = DepartureWatch();
      expect(watch.update(stop: 'S1', lat: 42.8, lon: -1.6, speed: 0, at: t0), isFalse);
      expect(watch.update(stop: 'S1', lat: 42.8, lon: -1.6, speed: 4, at: t0.add(const Duration(seconds: 1))), isFalse);
      expect(watch.update(stop: 'S1', lat: 42.8, lon: -1.6, speed: 4, at: t0.add(const Duration(seconds: 4))), isTrue);
      expect(watch.update(stop: 'S1', lat: 42.81, lon: -1.6, speed: 9, at: t0.add(const Duration(seconds: 9))), isFalse);
    });

    test('more than 50 m away, also when the speed is unknown', () {
      final watch = DepartureWatch();
      expect(watch.update(stop: 'S2', lat: 42.8, lon: -1.6, speed: 0, at: t0), isFalse);
      expect(watch.update(stop: 'S2', lat: 42.8003, lon: -1.6, speed: 0, at: t0), isFalse); // ~33 m
      expect(watch.update(stop: 'S2', lat: 42.8006, lon: -1.6, speed: 0, at: t0), isTrue); // ~67 m
    });

    test('walking to the door or a short stop never announces', () {
      final watch = DepartureWatch();
      watch.update(stop: 'S3', lat: 42.8, lon: -1.6, speed: 0, at: t0);
      expect(watch.update(stop: 'S3', lat: 42.8001, lon: -1.6, speed: 1.4, at: t0.add(const Duration(seconds: 20))), isFalse);
      expect(watch.update(stop: null, lat: 42.9, lon: -1.6, speed: 20, at: t0), isFalse);
    });
  });

  test('RB-RUTA-042: a group on foot says where to park, and the card writes it', () {
    Map<String, dynamic> p(int n) => {'id': n, 'kind': 'delivery', 'status': 'pending',
      'stop': 'ADDRESS:ES:31610:villava:ULZAMA|$n', 'address': 'Calle Ulzama $n',
      stopCodeKey: 'A-0$n'};
    final jobs = [p(1), p(3), p(5)];
    expect(nextStopAnnouncement(jobs),
        'En la próxima parada, á 1, tienes 3 paquetes en portales 1, 3 y 5. Aparca cerca del 3.');
    expect(nextStopAnnouncement(jobs, arrived: true),
        'Has llegado. En esta parada, á 1, tienes 3 paquetes en portales 1, 3 y 5. Aparca cerca del 3.');
    expect(NextStopSummary.operationFor(jobs), equals('3 paquetes en portal 1, 3, 5\nAparca cerca del 3 (por numeración)'));
    expect(nextStopAnnouncement(jobs), isNot(contains('Ulzama')));
  });

  test('Lockito 05-12-2026: the notices of a group fit the voice whole', () {
    Map<String, dynamic> p(int n) => {'id': n, 'kind': 'delivery', 'status': 'pending',
      'stop': 'ADDRESS:ES:31610:villava:ULZAMA|$n', 'address': 'Calle Ulzama $n',
      stopCodeKey: 'A-0$n', 'observationTags': ['bulky', 'fragile'],
      'observationsEnabled': true, 'observations': 'Dejar en la portería del bloque de enfrente'};
    final jobs = [p(1), p(1), p(3), p(3), p(5), p(5)];
    for (final arrived in [false, true]) {
      final text = nextStopAnnouncement(jobs, arrived: arrived);
      // Over the old limit of 80, which dropped it in silence.
      expect(text.length, greaterThan(80));
      expect(text.length, lessThanOrEqualTo(RiderVoice.maxText));
    }
  });
}
