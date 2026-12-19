class City {
  final String name;
  final double lat;
  final double lng;
  const City(this.name, this.lat, this.lng);
}

/// Egyptian governorate capitals, so the app works with location off and so he
/// can pin his home town instead of wherever he happens to be standing.
const List<City> egyptCities = <City>[
  City('القاهرة', 30.0444, 31.2357),
  City('الجيزة', 30.0131, 31.2089),
  City('الإسكندرية', 31.2001, 29.9187),
  City('المنصورة', 31.0409, 31.3785),
  City('الزقازيق', 30.5877, 31.5020),
  City('بنها', 30.4644, 31.1848),
  City('كفر الشيخ', 31.1107, 30.9388),
  City('طنطا', 30.7865, 31.0004),
  City('شبين الكوم', 30.5540, 31.0090),
  City('دمنهور', 31.0341, 30.4682),
  City('دمياط', 31.4165, 31.8133),
  City('بورسعيد', 31.2653, 32.3019),
  City('الإسماعيلية', 30.5965, 32.2715),
  City('السويس', 29.9668, 32.5498),
  City('العريش', 31.1316, 33.7984),
  City('الطور', 28.2410, 33.6222),
  City('الفيوم', 29.3084, 30.8428),
  City('بني سويف', 29.0661, 31.0994),
  City('المنيا', 28.0871, 30.7618),
  City('أسيوط', 27.1809, 31.1837),
  City('سوهاج', 26.5591, 31.6957),
  City('قنا', 26.1551, 32.7160),
  City('الأقصر', 25.6872, 32.6396),
  City('أسوان', 24.0889, 32.8998),
  City('الغردقة', 27.2579, 33.8116),
  City('الخارجة', 25.4390, 30.5586),
  City('مرسى مطروح', 31.3543, 27.2373),
];
