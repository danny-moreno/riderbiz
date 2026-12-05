import 'package:flutter_test/flutter_test.dart';
import 'package:riderbiz_mobile/features/workspace/workspace_store.dart';

void main() {
  test('RB-NAV-002/003: the navigator and the card over it are kept between sessions', () async {
    String? saved;
    WorkspaceStore open() => WorkspaceStore(readData: () async => saved, writeData: (v) async => saved = v);
    final store = open();
    await store.load();
    expect(store.navigator, 'google_maps');
    expect(store.mapsOverlay, 'ask');
    await store.savePreferences(navigatorApp: 'waze', overlay: 'on');
    await store.savePreferences(navigatorApp: 'apple_maps', overlay: 'maybe'); // ignored
    final again = open();
    await again.load();
    expect(again.navigator, 'waze');
    expect(again.mapsOverlay, 'on');
    store.dispose();
    again.dispose();
  });
}
