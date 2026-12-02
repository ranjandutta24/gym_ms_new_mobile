import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_ms/core/format.dart';
import 'package:gym_ms/core/theme.dart';
import 'package:gym_ms/widgets/plate.dart';

void main() {
  group('format', () {
    test('money in rupees', () {
      expect(money(1000), '₹1,000');
      expect(money('900.50'), '₹900.50');
      expect(money(null), '—');
    });
    test('API dates stay on the same calendar day', () {
      final d = toDate('2026-11-13')!;
      expect([d.year, d.month, d.day], [2026, 11, 13]);
    });
    test('durations and relative days', () {
      expect(duration(75), '1h 15m');
      expect(duration(45), '45m');
      expect(relDays(0), 'today');
      expect(relDays(-3), '3 days ago');
    });
    test('weekday numbers match the API (0 = Sunday)', () {
      expect(apiWeekday(DateTime(2026, 11, 15)), 0); // Sunday
      expect(apiWeekday(DateTime(2026, 11, 16)), 1); // Monday
    });
  });

  testWidgets('punch plate renders and responds to taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Scaffold(body: Center(child: PunchPlate(
        inside: false, blocked: false, busy: false, fraction: 0.5,
        label: 'Punch in', sub: 'Tap when you arrive', onTap: () => taps++,
      ))),
    ));
    expect(find.text('Punch in'), findsOneWidget);
    await tester.tap(find.text('Punch in'));
    expect(taps, 1);
  });
}
