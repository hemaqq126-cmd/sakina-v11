import 'dart:async';

import 'package:flutter/material.dart';

import 'main.dart' show ink, gold, ivory, muted;
import 'prayer_times.dart';

/// The prayer-first home screen: next prayer and how long is left, the five
/// times for the day, then the masbaha underneath, all in SAKINA's language.
class PrayerHomePage extends StatefulWidget {
  final PrayerTimes times;
  final String placeLabel;
  final bool fromGps;
  final VoidCallback onPickPlace;
  final int today;
  final int total;
  final VoidCallback onStart;
  final bool adhanOn;
  final ValueChanged<bool> onAdhanToggle;
  final bool exactGranted;
  final VoidCallback onFixPermission;
  final VoidCallback onTestAdhan;

  const PrayerHomePage({
    super.key,
    required this.times,
    required this.placeLabel,
    required this.fromGps,
    required this.onPickPlace,
    required this.today,
    required this.total,
    required this.onStart,
    required this.adhanOn,
    required this.onAdhanToggle,
    required this.exactGranted,
    required this.onFixPermission,
    required this.onTestAdhan,
  });

  @override
  State<PrayerHomePage> createState() => _PrayerHomePageState();
}

class _PrayerHomePageState extends State<PrayerHomePage> {
  Timer? _tick;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String _two(int v) => v.toString().padLeft(2, '0');

  String _countdown(Duration d) {
    if (d.isNegative) return 'الآن';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    if (h > 0) return '$h:${_two(m)}:${_two(s)}';
    return '$m:${_two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.times.day;
    final next = widget.times.nextAfter(_now);

    // The prayer before the next one, so the card can show how far through the
    // interval we are.
    final idx = day.indexWhere((p) => p.key == next.key);
    final previous = idx > 0
        ? day[idx - 1]
        : PrayerEntry(
            'العشاء',
            widget.times.isha.subtract(const Duration(days: 1)),
            'isha',
          );
    final span = next.time.difference(previous.time).inSeconds;
    final done = _now.difference(previous.time).inSeconds;
    final progress = span <= 0 ? 0.0 : (done / span).clamp(0.0, 1.0);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF11291F), ink, Color(0xFF050B08)],
        ),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
          children: [
            Row(
              children: [
                const Text('سَكِينَة',
                    style: TextStyle(
                        color: ivory,
                        fontSize: 23,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .3)),
                const Spacer(),
                InkWell(
                  onTap: widget.onPickPlace,
                  borderRadius: BorderRadius.circular(30),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: gold.withOpacity(.35)),
                      color: Colors.white.withOpacity(.03),
                    ),
                    child: Row(
                      children: [
                        Icon(widget.fromGps ? Icons.my_location : Icons.place_outlined,
                            size: 14, color: gold),
                        const SizedBox(width: 6),
                        Text(widget.placeLabel,
                            style: const TextStyle(color: ivory, fontSize: 12)),
                        const Icon(Icons.keyboard_arrow_down, size: 16, color: muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _nextPrayerCard(next, progress),
            const SizedBox(height: 14),
            _timesRow(day, next.key),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: _metric('ذكر اليوم', '${widget.today}')),
                const SizedBox(width: 12),
                Expanded(child: _metric('الإجمالي', '${widget.total}')),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onStart,
                icon: const Icon(Icons.spa_outlined),
                label: const Text('ابدأ التسبيح'),
                style: FilledButton.styleFrom(
                  backgroundColor: gold,
                  foregroundColor: ink,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle:
                      const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _adhanStrip(),
            if (!widget.exactGranted) ...[
              const SizedBox(height: 10),
              _permissionNote(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _nextPrayerCard(PrayerEntry next, double progress) {
    final left = next.time.difference(_now);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF1C4B39), Color(0xFF0E271E), Color(0xFF091A14)],
        ),
        border: Border.all(color: gold.withOpacity(.30)),
        boxShadow: [
          BoxShadow(color: gold.withOpacity(.10), blurRadius: 40, spreadRadius: 2),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('الصلاة الجاية',
                  style: TextStyle(color: muted, fontSize: 12, letterSpacing: 1.2)),
              const Spacer(),
              Text(next.clock,
                  style: const TextStyle(
                      color: gold, fontSize: 15, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 6),
          Text(next.name,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  color: ivory, fontSize: 38, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('باقي ${_countdown(left)}',
                  style: const TextStyle(
                      color: gold, fontSize: 17, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: Colors.white.withOpacity(.07),
              valueColor: AlwaysStoppedAnimation<Color>(gold.withOpacity(.85)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timesRow(List<PrayerEntry> day, String nextKey) {
    return Row(
      children: [
        for (final p in day)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: p.key == nextKey
                    ? gold.withOpacity(.10)
                    : Colors.white.withOpacity(.025),
                border: Border.all(
                  color: p.key == nextKey
                      ? gold.withOpacity(.45)
                      : gold.withOpacity(.10),
                ),
              ),
              child: Column(
                children: [
                  Text(p.name,
                      style: TextStyle(
                          color: p.key == nextKey ? gold : muted, fontSize: 11)),
                  const SizedBox(height: 5),
                  Text(p.clock.split(' ').first,
                      style: TextStyle(
                          color: p.key == nextKey ? ivory : ivory.withOpacity(.75),
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _metric(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.035),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withOpacity(.20)),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: gold, fontSize: 26, fontWeight: FontWeight.w300)),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      );

  Widget _adhanStrip() => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gold.withOpacity(.14)),
        ),
        child: Row(
          children: [
            Icon(widget.adhanOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                color: widget.adhanOn ? gold : muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('الأذان في وقته',
                      style: TextStyle(color: ivory, fontSize: 13)),
                  Text(
                    widget.adhanOn
                        ? 'هيأذن من التلفون في الخمس مواقيت'
                        : 'الأذان متوقف',
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: widget.onTestAdhan,
              style: TextButton.styleFrom(foregroundColor: muted),
              child: const Text('جرّب', style: TextStyle(fontSize: 12)),
            ),
            Switch(
              value: widget.adhanOn,
              onChanged: widget.onAdhanToggle,
              activeColor: gold,
            ),
          ],
        ),
      );

  Widget _permissionNote() => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: gold.withOpacity(.07),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gold.withOpacity(.28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('محتاج تفعيل «التنبيهات والمنبهات»',
                style: TextStyle(color: ivory, fontSize: 13)),
            const SizedBox(height: 4),
            const Text(
              'من غيره الأذان ممكن يتأخر أو ميشغلش والتلفون مقفول.',
              style: TextStyle(color: muted, fontSize: 11, height: 1.6),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onFixPermission,
                style: TextButton.styleFrom(foregroundColor: gold),
                child: const Text('افتح الإعدادات', style: TextStyle(fontSize: 12)),
              ),
            ),
          ],
        ),
      );
}
