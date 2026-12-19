import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/prayer_times.dart';

/// The reference values below were produced by the well-known adhan-js
/// implementation using the Egyptian General Authority of Survey method
/// (fajr 19.5°, isha 17.5°, dhuhr +1 minute, Shafi asr), for Cairo local time.
///
/// A wrong maghrib time is the one bug in this app that would actually hurt
/// someone, so this test is the gate: if it fails, do not ship.
void main() {
  int utcMinutes(DateTime t) => t.toUtc().hour * 60 + t.toUtc().minute;

  void check(String label, DateTime got, String reference, int cairoOffsetHours) {
    final parts = reference.split(':');
    final refUtc = int.parse(parts[0]) * 60 + int.parse(parts[1]) - cairoOffsetHours * 60;
    var diff = (utcMinutes(got) - refUtc).abs();
    if (diff > 720) diff = 1440 - diff; // across midnight
    expect(diff <= 1, isTrue,
        reason: '$label: got ${got.toUtc()}, reference $reference (UTC+$cairoOffsetHours)');
  }

  // city, lat, lng, date, Cairo offset (Egypt: +2 winter, +3 summer), times
  final cases = <List<Object>>[
    ['المنصورة', 31.0409, 31.3785, '2026-12-19', 2,
      ['05:14', '06:47', '11:53', '14:37', '16:56', '18:20']],
    ['المنصورة', 31.0409, 31.3785, '2026-06-21', 3,
      ['04:03', '05:51', '12:57', '16:34', '20:01', '21:37']],
    ['القاهرة', 30.0444, 31.2357, '2026-03-21', 2,
      ['04:31', '05:58', '12:03', '15:30', '18:07', '19:25']],
    ['الإسكندرية', 31.2001, 29.9187, '2026-09-23', 3,
      ['05:21', '06:49', '12:54', '16:19', '18:56', '20:14']],
    ['أسوان', 24.0889, 32.8998, '2027-07-04', 3,
      ['04:29', '06:05', '12:54', '16:13', '19:40', '21:05']],
  ];

  test('prayer times match the reference implementation across Egypt', () {
    for (final c in cases) {
      final date = DateTime.parse('${c[3]}T00:00:00Z');
      final t = PrayerTimes.compute(
        latitude: c[1] as double,
        longitude: c[2] as double,
        date: date,
      );
      final got = <DateTime>[t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha];
      final refs = c[5] as List<String>;
      const names = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];
      for (var i = 0; i < 6; i++) {
        check('${c[0]} ${c[3]} ${names[i]}', got[i], refs[i], c[4] as int);
      }
    }
  });

  test('the day is ordered and the next prayer rolls over', () {
    final t = PrayerTimes.compute(
      latitude: 31.0409,
      longitude: 31.3785,
      date: DateTime.parse('2026-12-19T00:00:00Z'),
    );
    final day = t.day;
    expect(day.length, 5);
    for (var i = 1; i < day.length; i++) {
      expect(day[i].time.isAfter(day[i - 1].time), isTrue);
    }
    // Roll-over is checked against the computed times, so the test does not
    // depend on the timezone of the machine running it.
    final afterDhuhr = t.nextAfter(t.dhuhr.add(const Duration(minutes: 1)));
    expect(afterDhuhr.key, 'asr');
    final afterIsha = t.nextAfter(t.isha.add(const Duration(minutes: 1)));
    expect(afterIsha.key, 'fajr');
    expect(afterIsha.time.isAfter(t.isha), isTrue);
  });

  test('clock label reads as Arabic 12 hour time', () {
    final t = PrayerTimes.compute(
      latitude: 31.0409,
      longitude: 31.3785,
      date: DateTime.parse('2026-12-19T00:00:00Z'),
    );
    final maghrib = t.day.firstWhere((p) => p.key == 'maghrib');
    expect(maghrib.clock.contains('م'), isTrue);
    final fajr = t.day.firstWhere((p) => p.key == 'fajr');
    expect(fajr.clock.contains('ص'), isTrue);
  });
}
