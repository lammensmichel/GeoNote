import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/widgets/ui.dart';

void main() {
  final now = DateTime(2026, 11, 30, 12);

  test('timeAgo en français', () {
    expect(timeAgo(now, now: now), "à l'instant");
    expect(timeAgo(now.subtract(const Duration(minutes: 12)), now: now), 'il y a 12 min');
    expect(timeAgo(now.subtract(const Duration(hours: 2)), now: now), 'il y a 2 h');
    expect(timeAgo(now.subtract(const Duration(days: 3)), now: now), 'il y a 3 j');
    expect(timeAgo(DateTime(2026, 11, 2), now: now), 'le 02/11');
  });

  test('distanceLabel', () {
    expect(distanceLabel(80), 'à 80 m');
    expect(distanceLabel(1234), 'à 1,2 km');
  });

  test('monthYear', () {
    expect(monthYear(DateTime(2026, 11, 3)), 'novembre 2026');
    expect(monthYear(DateTime(2026, 2, 1)), 'février 2026');
  });
}
