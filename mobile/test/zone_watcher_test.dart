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

    test('un rechargement au meme centre garde la reference', () async {
      // Reproduit onChanged -> rechargement -> setCenter(meme centre).
      const center = LatLng(50.8467, 4.3525);
      late final ZoneWatcher w;
      w = ZoneWatcher(
        fetchVersion: (_) async => versions.removeAt(0),
        onChanged: () {
          changes++;
          w.setCenter(center);
        },
      );
      w.setCenter(center);
      versions.addAll([1, 2, 3]);
      await w.poll(); // reference 1
      await w.poll(); // 2 : change -> rechargement au meme centre
      await w.poll(); // 3 : un nouveau message apres le rechargement est vu
      expect(changes, 2);
    });

    test('nouveau centre : reference lue tout de suite si actif', () async {
      watcher.setCenter(const LatLng(50.8467, 4.3525));
      versions.addAll([1, 7, 8]);
      watcher.start(); // lit 1
      await Future<void>.delayed(Duration.zero);
      watcher.setCenter(const LatLng(51.0543, 3.7174)); // lit 7 tout de suite
      await Future<void>.delayed(Duration.zero);
      await watcher.poll(); // 8 : change
      watcher.stop();
      expect(changes, 1);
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
