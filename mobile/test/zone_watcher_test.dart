import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/services/zone_watcher.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('ZoneWatcher', () {
    late List<int?> versions;
    late int changes;
    late ZoneWatcher watcher;

    setUp(() {
      versions = [];
      changes = 0;
      watcher = ZoneWatcher(
        fetchVersion: (_) async => versions.isEmpty ? null : versions.removeAt(0),
        onChanged: () => changes++,
      );
    });

    test('ne fait rien sans centre', () async {
      versions.add(1);
      await watcher.poll();
      expect(changes, 0);
      expect(versions, [1]);
    });

    test('la premiere version sert de reference', () async {
      watcher.setCenter(const LatLng(50.8467, 4.3525));
      versions.addAll([3, 3, 4, 4]);
      await watcher.poll();
      await watcher.poll();
      expect(changes, 0);
      await watcher.poll();
      expect(changes, 1);
      await watcher.poll();
      expect(changes, 1);
    });

    test('une erreur ne declenche pas de rechargement', () async {
      watcher.setCenter(const LatLng(50.8467, 4.3525));
      versions.addAll([2, null, 2]);
      await watcher.poll();
      await watcher.poll();
      await watcher.poll();
      expect(changes, 0);
    });

    test('changer de centre remet la reference a zero', () async {
      watcher.setCenter(const LatLng(50.8467, 4.3525));
      versions.addAll([5, 9]);
      await watcher.poll();
      watcher.setCenter(const LatLng(51.0543, 3.7174));
      await watcher.poll();
      expect(changes, 0);
    });

    test('start et stop', () {
      expect(watcher.isRunning, isFalse);
      watcher.start();
      expect(watcher.isRunning, isTrue);
      watcher.stop();
      expect(watcher.isRunning, isFalse);
    });
  });
}
