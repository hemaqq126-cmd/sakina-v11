// Offline prayer time calculation.
//
// Pure Dart, no plugins, no network. Solar position follows the NOAA / Meeus
// equations; the method parameters are the Egyptian General Authority of
// Survey (fajr 19.5°, isha 17.5°, dhuhr +1 min, Shafi asr).
//
// The numbers are checked against the reference adhan-js implementation in
// test/prayer_times_test.dart. If that test fails, do not ship.

import 'dart:math' as math;

class PrayerTimes {
  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;
  final double latitude;
  final double longitude;

  const PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    required this.latitude,
    required this.longitude,
  });

  /// The five prayers in order, for the home screen.
  List<PrayerEntry> get day => <PrayerEntry>[
        PrayerEntry('الفجر', fajr, 'fajr'),
        PrayerEntry('الظهر', dhuhr, 'dhuhr'),
        PrayerEntry('العصر', asr, 'asr'),
        PrayerEntry('المغرب', maghrib, 'maghrib'),
        PrayerEntry('العشاء', isha, 'isha'),
      ];

  /// The next prayer after [now], rolling to tomorrow's fajr when the day is
  /// finished.
  PrayerEntry nextAfter(DateTime now) {
    for (final p in day) {
      if (p.time.isAfter(now)) return p;
    }
    final tomorrow = PrayerTimes.compute(
      latitude: latitude,
      longitude: longitude,
      date: DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
    );
    return PrayerEntry('الفجر', tomorrow.fajr, 'fajr');
  }

  static const double fajrAngle = 19.5;
  static const double ishaAngle = 17.5;
  static const double _sunriseAngle = 0.833;
  static const int _dhuhrAdjustment = 1;

  /// Prayer times for a calendar [date] at a place.
  static PrayerTimes compute({
    required double latitude,
    required double longitude,
    required DateTime date,
  }) {
    // Days since the J2000.0 epoch, at 00:00 UTC of the given date.
    final utcMidnight = DateTime.utc(date.year, date.month, date.day);
    final jd = _julianDay(utcMidnight);

    final double decl = _declination(jd);
    final double eot = _equationOfTime(jd); // minutes
    final double noonUtcMinutes = 720 - 4 * longitude - eot; // solar noon, UTC

    final double latRad = _rad(latitude);
    final double decRad = _rad(decl);

    double hourAngle(double altitude) {
      final cosH = (math.sin(_rad(altitude)) - math.sin(latRad) * math.sin(decRad)) /
          (math.cos(latRad) * math.cos(decRad));
      if (cosH.isNaN) return double.nan;
      if (cosH > 1 || cosH < -1) return double.nan;
      return _deg(math.acos(cosH));
    }

    // Asr: shadow length equals the object height plus the noon shadow (Shafi).
    final double asrAltitude = _deg(math.atan(
      1 / (1 + (math.tan((latRad - decRad).abs()))),
    ));

    final hFajr = hourAngle(-fajrAngle);
    final hSunrise = hourAngle(-_sunriseAngle);
    final hAsr = hourAngle(asrAltitude);
    final hMaghrib = hourAngle(-_sunriseAngle);
    final hIsha = hourAngle(-ishaAngle);

    DateTime at(double minutesUtc, {int adjustment = 0}) {
      final rounded = (minutesUtc + adjustment).round();
      final base = DateTime.utc(date.year, date.month, date.day)
          .add(Duration(minutes: rounded));
      // The device timezone is what the user lives in; a prayer time is local.
      return base.toLocal();
    }

    final fajrMin = noonUtcMinutes - 4 * hFajr;
    final sunriseMin = noonUtcMinutes - 4 * hSunrise;
    final dhuhrMin = noonUtcMinutes;
    final asrMin = noonUtcMinutes + 4 * hAsr;
    final maghribMin = noonUtcMinutes + 4 * hMaghrib;
    final ishaMin = noonUtcMinutes + 4 * hIsha;

    return PrayerTimes(
      latitude: latitude,
      longitude: longitude,
      fajr: at(fajrMin),
      sunrise: at(sunriseMin),
      dhuhr: at(dhuhrMin, adjustment: _dhuhrAdjustment),
      asr: at(asrMin),
      maghrib: at(maghribMin),
      isha: at(ishaMin),
    );
  }

  static double _julianDay(DateTime utc) {
    final y = utc.year;
    final m = utc.month;
    final d = utc.day + 0.0;
    var year = y;
    var month = m;
    if (month <= 2) {
      year -= 1;
      month += 12;
    }
    final a = (year / 100).floor();
    final b = 2 - a + (a / 4).floor();
    return (365.25 * (year + 4716)).floor() +
        (30.6001 * (month + 1)).floor() +
        d +
        b -
        1524.5;
  }

  /// Apparent solar declination in degrees (Meeus, low precision is ample here).
  static double _declination(double jd) {
    final t = (jd - 2451545.0) / 36525.0;
    final l0 = _norm360(280.46646 + t * (36000.76983 + t * 0.0003032));
    final m = 357.52911 + t * (35999.05029 - t * 0.0001537);
    final mRad = _rad(m);
    final c = math.sin(mRad) * (1.914602 - t * (0.004817 + t * 0.000014)) +
        math.sin(2 * mRad) * (0.019993 - t * 0.000101) +
        math.sin(3 * mRad) * 0.000289;
    final trueLong = l0 + c;
    final omega = 125.04 - 1934.136 * t;
    final lambda = trueLong - 0.00569 - 0.00478 * math.sin(_rad(omega));
    final epsilon0 = 23 + (26 + ((21.448 - t * (46.815 + t * (0.00059 - t * 0.001813)))) / 60) / 60;
    final epsilon = epsilon0 + 0.00256 * math.cos(_rad(omega));
    return _deg(math.asin(math.sin(_rad(epsilon)) * math.sin(_rad(lambda))));
  }

  /// Equation of time in minutes (apparent minus mean solar time).
  static double _equationOfTime(double jd) {
    final t = (jd - 2451545.0) / 36525.0;
    final epsilon0 = 23 + (26 + ((21.448 - t * (46.815 + t * (0.00059 - t * 0.001813)))) / 60) / 60;
    final omega = 125.04 - 1934.136 * t;
    final epsilon = epsilon0 + 0.00256 * math.cos(_rad(omega));
    final l0 = _norm360(280.46646 + t * (36000.76983 + t * 0.0003032));
    final m = 357.52911 + t * (35999.05029 - t * 0.0001537);
    final e = 0.016708634 - t * (0.000042037 + t * 0.0000001267);
    final y = math.pow(math.tan(_rad(epsilon) / 2), 2).toDouble();
    final mRad = _rad(m);
    final eot = y * math.sin(2 * _rad(l0)) -
        2 * e * math.sin(mRad) +
        4 * e * y * math.sin(mRad) * math.cos(2 * _rad(l0)) -
        0.5 * y * y * math.sin(4 * _rad(l0)) -
        1.25 * e * e * math.sin(2 * mRad);
    return _deg(eot) * 4; // degrees -> minutes
  }

  static double _rad(double d) => d * math.pi / 180.0;
  static double _deg(double r) => r * 180.0 / math.pi;
  static double _norm360(double d) {
    final v = d % 360;
    return v < 0 ? v + 360 : v;
  }
}

class PrayerEntry {
  final String name;
  final DateTime time;
  final String key;
  const PrayerEntry(this.name, this.time, this.key);

  String get clock {
    final h24 = time.hour;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final m = time.minute.toString().padLeft(2, '0');
    final suffix = h24 < 12 ? 'ص' : 'م';
    return '$h12:$m $suffix';
  }
}
