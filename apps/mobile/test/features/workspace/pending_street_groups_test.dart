import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workday_screen.dart';

void main() {
  test('packages of one street are one block; different streets stay apart', () {
    Map<String, dynamic> job(int id, String address) => {'id': id, 'address': address};
    final byStop = {
      'ADDRESS:ES:31610:P1:ULZAMA|23': [job(1, 'Calle Ulzama 23, 1D'), job(2, 'C. ULZAMA 23 1D')],
      'ADDRESS:ES:31610:P1:ULZAMA|9': [job(3, 'Calle Ulzama 9, 2A')],
      'ADDRESS:ES:31610:P1:MAYOR|3': [job(4, 'Calle Mayor 3')],
    };
    final groups = pendingStreetGroups(byStop.keys, byStop);
    expect(groups.length, 2);
    expect(groups.first.jobs.length, 3);
    expect(groups.first.ids.length, 2);
    expect(groups.last.jobs.single['id'], 4);
  });
}
