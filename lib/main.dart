import 'dart:ui' show FontFeature;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cities.dart';
import 'native_bridge.dart';
import 'prayer_home.dart';
import 'prayer_times.dart';

const ink = Color(0xFF07130F);
const deep = Color(0xFF0D211A);
const emerald = Color(0xFF174333);
const gold = Color(0xFFD2B477);
const ivory = Color(0xFFF1E8D5);
const muted = Color(0xFFAFB9AE);

void main() => runApp(const SakinaApp());

class SakinaApp extends StatelessWidget {
  const SakinaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SAKINA | سكينة',
        builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink()),
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: ink,
          colorScheme: const ColorScheme.dark(
              primary: gold, secondary: emerald, surface: deep),
          useMaterial3: true,
          fontFamily: 'sans-serif',
        ),
        home: const SakinaShell(),
      );
}

class Dhikr {
  final String title, subtitle, source;
  final int suggestedGoal;
  const Dhikr(this.title, this.subtitle, this.source, this.suggestedGoal);
}

const dhikrItems = <Dhikr>[
  Dhikr('سُبْحَانَ اللَّهِ', 'تنزيه الله تعالى عن كل نقص', 'ذكر مطلق', 33),
  Dhikr('الْحَمْدُ لِلَّهِ', 'الثناء على الله وحمده', 'ذكر مطلق', 33),
  Dhikr('اللَّهُ أَكْبَرُ', 'الله أكبر من كل شيء', 'ذكر مطلق', 34),
  Dhikr('أَسْتَغْفِرُ اللَّهَ', 'طلب المغفرة من الله',
      'صحيح مسلم: كان النبي ﷺ يستغفر الله ويتوب إليه في اليوم مائة مرة', 100),
  Dhikr('لَا إِلَهَ إِلَّا اللَّهُ', 'إفراد الله بالعبادة', 'ذكر مطلق', 100),
  Dhikr('لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', 'تفويض الأمر والاستعانة بالله',
      'متفق عليه: كنز من كنوز الجنة', 100),
];

class SakinaShell extends StatefulWidget {
  const SakinaShell({super.key});
  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int tab = 0, count = 0, total = 0, today = 0, goal = 33, selectedDhikr = 0;
  bool haptics = true;
  bool adhanOn = true;
  bool fromGps = true;
  bool exactGranted = false;
  City place = egyptCities[3];
  late PrayerTimes times = _computeFor(place, DateTime.now());

  late final AnimationController ambience = AnimationController(
      vsync: this, duration: const Duration(seconds: 18))
    ..repeat();
  late final AnimationController pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      lowerBound: .96,
      upperBound: 1)
    ..repeat(reverse: true);

  static PrayerTimes _computeFor(City c, DateTime day) => PrayerTimes.compute(
      latitude: c.lat, longitude: c.lng, date: day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ambience.dispose();
    pulse.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPrayerState();
    }
  }

  String get _todayKey {
    final d = DateTime.now();
    return 'today_${d.year}_${d.month}_${d.day}';
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final savedDay = p.getString('day_key');
    final savedCity = p.getInt('city_index') ?? 3;
    if (!mounted) return;
    setState(() {
      count = p.getInt('count') ?? 0;
      total = p.getInt('total') ?? 0;
      goal = p.getInt('goal') ?? 33;
      selectedDhikr =
          (p.getInt('dhikr') ?? 0).clamp(0, dhikrItems.length - 1).toInt();
      haptics = p.getBool('haptics') ?? true;
      adhanOn = p.getBool('adhan_on') ?? true;
      fromGps = p.getBool('use_gps') ?? true;
      place = egyptCities[savedCity.clamp(0, egyptCities.length - 1).toInt()];
      today = savedDay == _todayKey ? (p.getInt(_todayKey) ?? 0) : 0;
      times = _computeFor(place, DateTime.now());
    });
    await _refreshPrayerState();
    if (fromGps) await _locateQuietly();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('count', count);
    await p.setInt('total', total);
    await p.setInt('goal', goal);
    await p.setInt('dhikr', selectedDhikr);
    await p.setBool('haptics', haptics);
    await p.setBool('adhan_on', adhanOn);
    await p.setBool('use_gps', fromGps);
    await p.setInt('city_index', egyptCities.indexOf(place));
    await p.setString('day_key', _todayKey);
    await p.setInt(_todayKey, today);
  }

  Future<void> _refreshPrayerState() async {
    final granted = await NativeBridge.exactAlarmGranted();
    if (!mounted) return;
    setState(() {
      exactGranted = granted;
      times = _computeFor(place, DateTime.now());
    });
    await _scheduleAdhan();
  }

  /// Asks the phone where it is; falls back silently to the chosen city.
  Future<void> _locateQuietly() async {
    final fix = await NativeBridge.locate();
    if (fix == null || !mounted) return;
    final parts = fix.split(',');
    if (parts.length != 2) return;
    final lat = double.tryParse(parts[0]);
    final lng = double.tryParse(parts[1]);
    if (lat == null || lng == null) return;
    setState(() {
      times = PrayerTimes.compute(
          latitude: lat, longitude: lng, date: DateTime.now());
      fromGps = true;
    });
    await _save();
    await _scheduleAdhan();
  }

  Future<void> _locateFromButton() async {
    final fix = await NativeBridge.locate();
    if (!mounted) return;
    if (fix == null) {
      _snack('مش قادر أوصل للموقع. اختار مدينتك من القايمة.');
      return;
    }
    final parts = fix.split(',');
    final lat = double.tryParse(parts[0]);
    final lng = double.tryParse(parts[1]);
    if (lat == null || lng == null) return;
    setState(() {
      times = PrayerTimes.compute(
          latitude: lat, longitude: lng, date: DateTime.now());
      fromGps = true;
    });
    await _save();
    await _scheduleAdhan();
    _snack('ظبطت المواقيت على موقعك الحالي.');
  }

  /// Schedules the next ten days of adhan with Android, so it fires with the
  /// screen off and keeps firing if the app is not opened for a while.
  Future<void> _scheduleAdhan() async {
    if (!adhanOn) {
      await NativeBridge.cancelAdhan();
      return;
    }
    final now = DateTime.now();
    final at = <int>[];
    final labels = <String>[];
    for (var d = 0; d < 10; d++) {
      final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
      final t = _computeFor(place, day);
      for (final entry in t.day) {
        if (entry.time.isAfter(now.add(const Duration(seconds: 20)))) {
          at.add(entry.time.millisecondsSinceEpoch);
          labels.add(entry.name);
        }
      }
    }
    await NativeBridge.scheduleAdhan(at, labels);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(text, style: const TextStyle(color: ivory)),
        backgroundColor: deep,
        behavior: SnackBarBehavior.floating,
      ));
  }

  void _tapDhikr() {
    setState(() {
      count++;
      total++;
      today++;
    });
    if (haptics) HapticFeedback.selectionClick();
    _save();
  }

  void _reset() {
    setState(() => count = 0);
    _save();
  }

  void _chooseDhikr(int i) {
    setState(() {
      selectedDhikr = i;
      goal = dhikrItems[i].suggestedGoal;
      count = 0;
    });
    _save();
  }

  Future<void> _pickPlace() async {
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: deep,
      builder: (ctx) => SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Text('اختار مدينتك',
                  style: TextStyle(
                      color: ivory, fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, 'gps'),
              icon: const Icon(Icons.my_location, size: 18, color: gold),
              label: const Text('استخدم موقعي الحالي',
                  style: TextStyle(color: gold)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: egyptCities.length,
                itemBuilder: (c, i) {
                  final city = egyptCities[i];
                  return ListTile(
                    title: Text(city.name,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: ivory, fontSize: 17)),
                    trailing: !fromGps && city.name == place.name
                        ? const Icon(Icons.check, color: gold, size: 18)
                        : null,
                    onTap: () => Navigator.pop(ctx, city),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (picked is String) {
      await _locateFromButton();
      return;
    }
    if (picked is City) {
      setState(() {
        place = picked;
        fromGps = false;
        times = _computeFor(place, DateTime.now());
      });
      await _save();
      await _scheduleAdhan();
    }
  }

  Future<void> _toggleAdhan(bool v) async {
    setState(() => adhanOn = v);
    await _save();
    if (v) {
      await NativeBridge.requestNotificationPermission();
      await _refreshPrayerState();
      if (!mounted) return;
      if (!exactGranted) {
        _snack('فعّل «التنبيهات والمنبهات» من الإعدادات عشان الأذان يشتغل والتلفون مقفول.');
      }
    } else {
      await NativeBridge.cancelAdhan();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PrayerHomePage(
        times: times,
        placeLabel: fromGps ? 'موقعي الحالي' : place.name,
        fromGps: fromGps,
        onPickPlace: _pickPlace,
        today: today,
        total: total,
        onStart: () => setState(() => tab = 1),
        adhanOn: adhanOn,
        onAdhanToggle: _toggleAdhan,
        exactGranted: exactGranted,
        onFixPermission: () async {
          await NativeBridge.openExactAlarmSettings();
          await Future<void>.delayed(const Duration(seconds: 2));
          await _refreshPrayerState();
        },
        onTestAdhan: () => NativeBridge.playAdhanNow(),
      ),
      _TasbeehPage(
        count: count,
        goal: goal,
        dhikr: dhikrItems[selectedDhikr],
        pulse: pulse,
        onTap: _tapDhikr,
        onReset: _reset,
        onGoal: (v) {
          setState(() => goal = v);
          _save();
        },
        onChoose: () => _showDhikrPicker(),
      ),
      _LibraryPage(onChoose: (i) {
        _chooseDhikr(i);
        setState(() => tab = 1);
      }),
      _StatsPage(total: total, today: today, count: count, goal: goal),
      _SettingsPage(
        haptics: haptics,
        onHaptics: (v) {
          setState(() => haptics = v);
          _save();
        },
        adhanOn: adhanOn,
        onAdhan: _toggleAdhan,
        placeLabel: fromGps ? 'موقعي الحالي' : place.name,
        onPickPlace: _pickPlace,
        exactGranted: exactGranted,
        onFixPermission: () async {
          await NativeBridge.openExactAlarmSettings();
          await Future<void>.delayed(const Duration(seconds: 2));
          await _refreshPrayerState();
        },
        onTestAdhan: () => NativeBridge.playAdhanNow(),
        onLocate: _locateFromButton,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
              child: AnimatedBuilder(
                  animation: ambience,
                  builder: (_, __) => CustomPaint(
                      painter: StarFieldPainter(ambience.value)))),
          IndexedStack(index: tab, children: pages),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        backgroundColor: const Color(0xFF0B1C15),
        indicatorColor: gold.withOpacity(.16),
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.mosque_outlined), label: 'المواقيت'),
          NavigationDestination(
              icon: Icon(Icons.radio_button_checked), label: 'السبحة'),
          NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'الأذكار'),
          NavigationDestination(icon: Icon(Icons.insights_rounded), label: 'إنجازي'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'الإعدادات'),
        ],
      ),
    );
  }

  void _showDhikrPicker() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: deep,
        builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(18), children: [
            const Text('اختر الذكر',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: ivory, fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            for (var i = 0; i < dhikrItems.length; i++)
              ListTile(
                title: Text(dhikrItems[i].title,
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: ivory, fontSize: 19)),
                subtitle: Text('الهدف المقترح: ${dhikrItems[i].suggestedGoal}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: muted)),
                onTap: () {
                  _chooseDhikr(i);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      );
}

class PageFrame extends StatelessWidget {
  final String title;
  final Widget child;
  const PageFrame({super.key, required this.title, required this.child});
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF11291F), ink, Color(0xFF050B08)])),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: ivory,
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .3)),
              const SizedBox(height: 14),
              Expanded(child: child),
            ],
          ),
        ),
      );
}

class _TasbeehPage extends StatelessWidget {
  final int count, goal;
  final Dhikr dhikr;
  final AnimationController pulse;
  final VoidCallback onTap, onReset, onChoose;
  final ValueChanged<int> onGoal;
  const _TasbeehPage(
      {required this.count,
      required this.goal,
      required this.dhikr,
      required this.pulse,
      required this.onTap,
      required this.onReset,
      required this.onGoal,
      required this.onChoose});
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'السبحة الإلكترونية',
        child: SingleChildScrollView(
            child: Column(children: [
          const SizedBox(height: 4),
          Text(dhikr.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: ivory,
                  fontSize: 27,
                  height: 1.8,
                  fontWeight: FontWeight.w500)),
          TextButton.icon(
              onPressed: onChoose,
              icon: const Icon(Icons.keyboard_arrow_down, size: 18),
              label: const Text('تغيير الذكر'),
              style: TextButton.styleFrom(foregroundColor: gold)),
          const SizedBox(height: 16),
          Text('$count',
              key: const Key('counter'),
              style: const TextStyle(
                  color: gold,
                  fontSize: 76,
                  fontWeight: FontWeight.w200,
                  height: 1.1,
                  fontFeatures: [FontFeature.tabularFigures()])),
          Text('من $goal', style: const TextStyle(color: muted, fontSize: 14)),
          const SizedBox(height: 25),
          AnimatedBuilder(
            animation: pulse,
            builder: (_, child) => Transform.scale(scale: pulse.value, child: child),
            child: GestureDetector(
              onTap: onTap,
              child: Container(
                width: 218,
                height: 218,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [
                    Color(0xFF37634D),
                    Color(0xFF153527),
                    Color(0xFF08150F)
                  ]),
                  border: Border.all(color: gold.withOpacity(.9), width: 1.4),
                  boxShadow: [
                    BoxShadow(
                        color: gold.withOpacity(.15),
                        blurRadius: 42,
                        spreadRadius: 5),
                    BoxShadow(
                        color: emerald.withOpacity(.7),
                        blurRadius: 25,
                        spreadRadius: -4)
                  ],
                ),
                child: Stack(alignment: Alignment.center, children: [
                  CustomPaint(
                      size: const Size(194, 194),
                      painter: BeadRingPainter()),
                  const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.touch_app_rounded, color: gold, size: 43),
                        SizedBox(height: 9),
                        Text('اضغط للتسبيح',
                            style: TextStyle(
                                color: ivory,
                                fontSize: 15,
                                fontWeight: FontWeight.w500))
                      ]),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(alignment: WrapAlignment.center, spacing: 9, children: [
            for (final v in [33, 100, 1000])
              ChoiceChip(
                  label: Text('$v'),
                  selected: goal == v,
                  onSelected: (_) => onGoal(v),
                  selectedColor: gold.withOpacity(.24),
                  labelStyle: TextStyle(color: goal == v ? gold : ivory))
          ]),
          const SizedBox(height: 9),
          TextButton.icon(
              onPressed: onReset,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('تصفير عداد الجلسة'),
              style: TextButton.styleFrom(foregroundColor: muted)),
        ])),
      );
}

class _LibraryPage extends StatelessWidget {
  final ValueChanged<int> onChoose;
  const _LibraryPage({required this.onChoose});
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'مكتبة الأذكار',
        child: ListView(padding: const EdgeInsets.only(bottom: 12), children: [
          const Text('اختر ذكرًا لبدء جلسة جديدة. الأعداد أهداف اختيارية وليست شرطًا لصحة الذكر.',
              textAlign: TextAlign.right,
              style: TextStyle(color: muted, height: 1.8)),
          const SizedBox(height: 12),
          for (var i = 0; i < dhikrItems.length; i++)
            Card(
              color: Colors.white.withOpacity(.045),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                  side: BorderSide(color: gold.withOpacity(.12))),
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                leading: const Icon(Icons.spa_outlined, color: gold),
                title: Text(dhikrItems[i].title,
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: ivory, fontSize: 19)),
                subtitle: Text(
                    '${dhikrItems[i].subtitle}\n${dhikrItems[i].source}',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: muted, height: 1.6, fontSize: 11)),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_left, color: gold),
                onTap: () => onChoose(i),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
              'تنبيه: الأذكار المعروضة هنا أذكار عامة، وعند ذكر فضل أو عدد مخصوص نحرص على إظهار مصدره. راجع المصادر الشرعية عند التوسع في المكتبة.',
              textAlign: TextAlign.right,
              style: TextStyle(color: gold, fontSize: 11, height: 1.7)),
        ]),
      );
}

class _StatsPage extends StatelessWidget {
  final int total, today, count, goal;
  const _StatsPage(
      {required this.total, required this.today, required this.count, required this.goal});
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'إنجازك في الذكر',
        child: ListView(children: [
          _StatCard(label: 'إجمالي التسبيحات المحفوظة', value: '$total'),
          const SizedBox(height: 12),
          _StatCard(label: 'تسبيحات اليوم', value: '$today'),
          const SizedBox(height: 12),
          _StatCard(label: 'الجلسة الحالية', value: '$count / $goal'),
          const SizedBox(height: 25),
          const Text('الأرقام وسيلة للمتابعة فقط؛ وليست مقياسًا لقبول العبادة أو الإخلاص.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, height: 1.9)),
        ]),
      );
}

class _StatCard extends StatelessWidget {
  final String label, value;
  const _StatCard({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(21),
        decoration: BoxDecoration(
            color: emerald.withOpacity(.45),
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: gold.withOpacity(.2))),
        child: Column(children: [
          Text(value,
              style: const TextStyle(
                  color: gold, fontSize: 34, fontWeight: FontWeight.w300)),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(color: ivory, fontSize: 13))
        ]),
      );
}

class _SettingsPage extends StatelessWidget {
  final bool haptics, adhanOn, exactGranted;
  final ValueChanged<bool> onHaptics, onAdhan;
  final String placeLabel;
  final VoidCallback onPickPlace, onFixPermission, onTestAdhan, onLocate;
  const _SettingsPage({
    required this.haptics,
    required this.onHaptics,
    required this.adhanOn,
    required this.onAdhan,
    required this.placeLabel,
    required this.onPickPlace,
    required this.exactGranted,
    required this.onFixPermission,
    required this.onTestAdhan,
    required this.onLocate,
  });
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'الإعدادات',
        child: ListView(children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('الصلاة والأذان',
                style: TextStyle(
                    color: gold, fontSize: 13, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined, color: gold),
            title: const Text('المكان',
                textAlign: TextAlign.right,
                style: TextStyle(color: ivory)),
            subtitle: Text(placeLabel,
                textAlign: TextAlign.right,
                style: const TextStyle(color: muted)),
            trailing: const Icon(Icons.chevron_left, color: gold),
            onTap: onPickPlace,
          ),
          ListTile(
            leading: const Icon(Icons.my_location, color: gold),
            title: const Text('حدد موقعي دلوقتي',
                textAlign: TextAlign.right,
                style: TextStyle(color: ivory)),
            subtitle: const Text('بيحتاج إذن الموقع',
                textAlign: TextAlign.right,
                style: TextStyle(color: muted)),
            onTap: onLocate,
          ),
          SwitchListTile(
            value: adhanOn,
            onChanged: onAdhan,
            activeColor: gold,
            secondary: const Icon(Icons.volume_up_rounded, color: gold),
            title: const Text('الأذان في وقته',
                textAlign: TextAlign.right, style: TextStyle(color: ivory)),
            subtitle: const Text('هيأذن من سماعة التلفون في الخمس مواقيت',
                textAlign: TextAlign.right, style: TextStyle(color: muted)),
          ),
          ListTile(
            leading: Icon(exactGranted ? Icons.check_circle : Icons.error_outline,
                color: exactGranted ? gold : const Color(0xFFE0A46B)),
            title: const Text('التنبيهات والمنبهات',
                textAlign: TextAlign.right,
                style: TextStyle(color: ivory)),
            subtitle: Text(
                exactGranted
                    ? 'مفعّلة — الأذان هيشتغل والتلفون مقفول'
                    : 'مش مفعّلة — اضغط لتفعيلها',
                textAlign: TextAlign.right,
                style: const TextStyle(color: muted)),
            trailing: exactGranted
                ? null
                : TextButton(
                    onPressed: onFixPermission,
                    style: TextButton.styleFrom(foregroundColor: gold),
                    child: const Text('افتح')),
            onTap: exactGranted ? null : onFixPermission,
          ),
          ListTile(
            leading: const Icon(Icons.play_circle_outline, color: gold),
            title: const Text('جرّب صوت الأذان',
                textAlign: TextAlign.right, style: TextStyle(color: ivory)),
            subtitle: const Text('بيشغل الأذان دلوقتي عشان تسمعه',
                textAlign: TextAlign.right, style: TextStyle(color: muted)),
            onTap: onTestAdhan,
          ),
          const Divider(color: Color(0x334D6959)),
          SwitchListTile(
            value: haptics,
            onChanged: onHaptics,
            activeColor: gold,
            secondary: const Icon(Icons.vibration, color: gold),
            title: const Text('اهتزاز عند التسبيح',
                textAlign: TextAlign.right, style: TextStyle(color: ivory)),
          ),
          const ListTile(
              leading: Icon(Icons.dark_mode_outlined, color: gold),
              title: Text('المظهر السينمائي الداكن',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text('الأخضر الزمردي والذهبي الهادئ',
                  textAlign: TextAlign.right, style: TextStyle(color: muted))),
          const ListTile(
              leading: Icon(Icons.info_outline, color: gold),
              title: Text('عن سكينة',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text(
                  'رفيق بسيط يعينك على ذكر الله ومواقيت الصلاة. يعمل محليًا دون حساب ولا إنترنت.',
                  textAlign: TextAlign.right, style: TextStyle(color: muted))),
          const Padding(
            padding: EdgeInsets.all(15),
            child: Text('لا توجد إعلانات أو عناصر تنافس الذكر داخل التجربة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: gold, fontSize: 12)),
          ),
        ]),
      );
}

class StarFieldPainter extends CustomPainter {
  final double phase;
  StarFieldPainter(this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x55D2B477);
    for (int i = 0; i < 34; i++) {
      final x = ((i * 73.7) % size.width);
      final baseY = ((i * 47.3) % size.height);
      final y = (baseY + phase * (i.isEven ? 9 : -7) + size.height) % size.height;
      final r = 0.5 + (i % 3) * .35;
      canvas.drawCircle(Offset(x, y), r, p);
    }
  }

  @override
  bool shouldRepaint(covariant StarFieldPainter old) => old.phase != phase;
}

class BeadRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * .43;
    final bead = Paint()..color = const Color(0x88D2B477);
    final glow = Paint()..color = const Color(0x22F1D59A);
    for (int i = 0; i < 36; i++) {
      final a = (i / 36) * math.pi * 2 - math.pi / 2;
      final pos = center + Offset(math.cos(a) * radius, math.sin(a) * radius);
      canvas.drawCircle(pos, 3.3, glow..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.drawCircle(pos, 2.1, bead..maskFilter = null);
    }
  }

  @override
  bool shouldRepaint(covariant BeadRingPainter old) => false;
}
