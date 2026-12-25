/// Static Vedic reference data and client-side 45-day ephemeris.
/// Indices are canonical and shared with functions/src/vedic.ts.
library;

import 'dart:math' as math;

const List<String> nakshatras = [
  'Ashwini', 'Bharani', 'Krittika', 'Rohini', 'Mrigashira', 'Ardra',
  'Punarvasu', 'Pushya', 'Ashlesha', 'Magha', 'Purva Phalguni',
  'Uttara Phalguni', 'Hasta', 'Chitra', 'Swati', 'Vishakha', 'Anuradha',
  'Jyeshtha', 'Mula', 'Purva Ashadha', 'Uttara Ashadha', 'Shravana',
  'Dhanishta', 'Shatabhisha', 'Purva Bhadrapada', 'Uttara Bhadrapada', 'Revati',
];

/// Tamil common names for display alongside the Sanskrit name.
const List<String> nakshatrasTamilCommon = [
  'Ashwini', 'Bharani', 'Karthigai', 'Rohini', 'Mirugaseeridam', 'Thiruvathirai',
  'Punarpoosam', 'Poosam', 'Ayilyam', 'Magam', 'Pooram', 'Uthiram', 'Hastham',
  'Chithirai', 'Swathi', 'Visakam', 'Anusham', 'Kettai', 'Moolam', 'Pooradam',
  'Uthiradam', 'Thiruvonam', 'Avittam', 'Sadhayam', 'Poorattathi',
  'Uthirattathi', 'Revathi',
];

enum CalendarSystem { tamilSolar, amantaLunar }

/// Tamil solar months: index 0 = Chithirai (Sun in Mesha).
const List<String> tamilSolarMonths = [
  'Chithirai', 'Vaikasi', 'Aani', 'Aadi', 'Avani', 'Purattasi',
  'Aippasi', 'Karthigai', 'Margazhi', 'Thai', 'Maasi', 'Panguni',
];

/// Amanta lunar months: index 0 = Chaitra.
const List<String> amantaLunarMonths = [
  'Chaitra', 'Vaishakha', 'Jyeshtha', 'Ashadha', 'Shravana', 'Bhadrapada',
  'Ashwin', 'Kartika', 'Margashirsha', 'Pausha', 'Magha', 'Phalguna',
];

List<String> monthsFor(CalendarSystem c) =>
    c == CalendarSystem.tamilSolar ? tamilSolarMonths : amantaLunarMonths;

String nakshatraLabel(int i) =>
    nakshatras[i] == nakshatrasTamilCommon[i]
        ? nakshatras[i]
        : '${nakshatrasTamilCommon[i]} (${nakshatras[i]})';

const List<String> tithiNames = [
  'Prathamai (Pratipada)',
  'Dwitiya',
  'Tritiya',
  'Chaturthi',
  'Panchami',
  'Shashthi',
  'Saptami',
  'Ashtami',
  'Navami',
  'Dashami',
  'Ekadashi',
  'Dwadashi',
  'Trayodashi',
  'Chaturdashi',
];

String tithiLabel(int index) {
  if (index == 14) return 'Shukla (Valarpirai) · Pournami';
  if (index == 29) return 'Krishna (Theipirai) · Amavasai';
  final paksha =
      index < 15 ? 'Shukla (Valarpirai)' : 'Krishna (Theipirai)';
  return '$paksha · ${tithiNames[index % 15]}';
}

/// Preset Tamil Nadu cities for one-tap selection.
const List<({String name, double lat, double lon, double tz})> tamilNaduCities = [
  (name: 'Chennai, Tamil Nadu', lat: 13.0827, lon: 80.2707, tz: 5.5),
  (name: 'Coimbatore, Tamil Nadu', lat: 11.0168, lon: 76.9558, tz: 5.5),
  (name: 'Madurai, Tamil Nadu', lat: 9.9252, lon: 78.1198, tz: 5.5),
  (name: 'Tiruchirappalli, Tamil Nadu', lat: 10.7905, lon: 78.7047, tz: 5.5),
  (name: 'Salem, Tamil Nadu', lat: 11.6643, lon: 78.1460, tz: 5.5),
  (name: 'Tirunelveli, Tamil Nadu', lat: 8.7139, lon: 77.7567, tz: 5.5),
  (name: 'Thanjavur, Tamil Nadu', lat: 10.7870, lon: 79.1378, tz: 5.5),
  (name: 'Kumbakonam, Tamil Nadu', lat: 10.9602, lon: 79.3845, tz: 5.5),
];

/// Supported advance alert offsets (in days before the star birthday).
const List<({int days, String label})> alertOffsetOptions = [
  (days: 0, label: 'On the day'),
  (days: 1, label: '1 day before'),
  (days: 7, label: '1 week before'),
  (days: 30, label: '1 month before'),
];

class ScheduleDay {
  final int offsetDays;
  final String date; // YYYY-MM-DD
  final int nakshatra;
  final int tamilMonth;
  final int amantaMonth;
  final int tithi;

  const ScheduleDay({
    required this.offsetDays,
    required this.date,
    required this.nakshatra,
    required this.tamilMonth,
    required this.amantaMonth,
    required this.tithi,
  });

  factory ScheduleDay.fromMap(Map<String, dynamic> m, int fallbackOffset) =>
      ScheduleDay(
        offsetDays: (m['offsetDays'] as num?)?.toInt() ?? fallbackOffset,
        date: m['date'] as String? ?? '',
        nakshatra: (m['nakshatra'] as num).toInt(),
        tamilMonth: (m['tamilMonth'] as num?)?.toInt() ?? 0,
        amantaMonth: (m['amantaMonth'] as num?)?.toInt() ?? 0,
        tithi: (m['tithi'] as num?)?.toInt() ?? 0,
      );
}

double _norm(double d) => ((d % 360) + 360) % 360;

({double sun, double moon}) _sunMoonSidereal(DateTime utc) {
  const rad = math.pi / 180;
  double s(double deg) => math.sin(deg * rad);
  final jd = utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5;
  final t = (jd - 2451545.0) / 36525.0;
  final ayanamsha = 23.853056 + 1.396042 * t;

  final l0 = 280.46646 + 36000.76983 * t;
  final m = 357.52911 + 35999.05029 * t;
  final c = (1.914602 - 0.004817 * t) * s(m) +
      0.019993 * s(2 * m) +
      0.000289 * s(3 * m);
  final sunTrop = l0 + c;

  final lp = 218.3164477 + 481267.88123421 * t;
  final d = 297.8501921 + 445267.1114034 * t;
  final mp = 134.9633964 + 477198.8675055 * t;
  final f = 93.2720950 + 483202.0175233 * t;
  final moonTrop = lp +
      6.288774 * s(mp) +
      1.274027 * s(2 * d - mp) +
      0.658314 * s(2 * d) +
      0.213618 * s(2 * mp) -
      0.185116 * s(m) -
      0.114332 * s(2 * f) +
      0.058793 * s(2 * d - 2 * mp) +
      0.057066 * s(2 * d - m - mp) +
      0.053322 * s(2 * d + mp) +
      0.045758 * s(2 * d - m) -
      0.040923 * s(m - mp) -
      0.034720 * s(d) -
      0.030383 * s(m + mp) +
      0.015327 * s(2 * d - 2 * f);

  return (sun: _norm(sunTrop - ayanamsha), moon: _norm(moonTrop - ayanamsha));
}

int _prevailingNakshatra(double moon1, double moon2) {
  const span = 360.0 / 27.0;
  final start = _norm(moon1);
  var travel = _norm(moon2) - start;
  if (travel < 0) travel += 360;
  if (travel == 0) return (start / span).floor();
  var pos = start;
  final end = start + travel;
  var bestIdx = (start / span).floor();
  var bestShare = -1.0;
  while (pos < end - 1e-9) {
    final boundary = ((pos / span + 1e-9).floor() + 1) * span;
    final segEnd = math.min(boundary, end);
    final idx = (_norm((pos + segEnd) / 2) / span).floor();
    final share = (segEnd - pos) / travel;
    if (share > bestShare) {
      bestShare = share;
      bestIdx = idx;
    }
    pos = segEnd;
  }
  return bestIdx;
}

/// Generates the next [days] (default 45) of prevailing Nakshatras and months
/// for the given location (defaulting to Chennai, Tamil Nadu).
List<ScheduleDay> generateSchedule({
  DateTime? nowUtc,
  int days = 45,
  double lat = 13.0827,
  double lon = 80.2707,
  double tzHours = 5.5,
}) {
  final baseUtc = (nowUtc ?? DateTime.now()).toUtc();
  final out = <ScheduleDay>[];
  for (var i = 0; i < days; i++) {
    final targetLocal = baseUtc
        .add(Duration(days: i, minutes: (tzHours * 60).round()));
    final y = targetLocal.year, m = targetLocal.month, d = targetLocal.day;
    // Approximate local sunrise (6:00 AM local time) in UTC
    final sr1 = DateTime.utc(y, m, d, 6)
        .subtract(Duration(minutes: (tzHours * 60).round()));
    final sr2 = sr1.add(const Duration(hours: 24));
    final p1 = _sunMoonSidereal(sr1);
    final p2 = _sunMoonSidereal(sr2);
    final nak = _prevailingNakshatra(p1.moon, p2.moon);
    final tamilMonth = (_norm(p1.sun) / 30).floor();
    final elong = _norm(p1.moon - p1.sun);
    final sunAtNewMoon = _norm(p1.sun - (elong / 12.19) * 0.9856);
    final amanta = ((sunAtNewMoon / 30).floor() + 1) % 12;
    final tithi = (elong / 12).floor();
    final dateStr =
        '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
    out.add(ScheduleDay(
      offsetDays: i,
      date: dateStr,
      nakshatra: nak,
      tamilMonth: tamilMonth,
      amantaMonth: amanta,
      tithi: tithi,
    ));
  }
  return out;
}

const List<String> samvatsaras = [
  'Prabhava', 'Vibhava', 'Shukla', 'Pramodoota', 'Prajothpatti',
  'Angirasa', 'Shrimukha', 'Bhava', 'Yuva', 'Dhatu',
  'Ishvara', 'Bahudhanya', 'Pramathi', 'Vikrama', 'Vrisha',
  'Chitrabhanu', 'Svabhanu', 'Tarana', 'Parthiva', 'Vyaya',
  'Sarvajit', 'Sarvadhari', 'Virodhi', 'Vikruti', 'Khara',
  'Nandana', 'Vijaya', 'Jaya', 'Manmatha', 'Durmukhi',
  'Hevilambi', 'Vilambi', 'Vikari', 'Sharvari', 'Plava',
  'Shubhakrit', 'Shobhakrit', 'Krodhi', 'Vishvavasu', 'Parabhava',
  'Plavanga', 'Kilaka', 'Saumya', 'Sadharana', 'Virodhikrit',
  'Paridhavi', 'Pramadicha', 'Ananda', 'Rakshasa', 'Nala',
  'Pingala', 'Kalayukti', 'Siddharthi', 'Raudra', 'Durmati',
  'Dundubhi', 'Rudhirodgari', 'Raktakshi', 'Krodhana', 'Akshaya',
];

const List<String> _varas = [
  'Induvasara (Monday)',
  'Bhaumavasara (Tuesday)',
  'Saumyavasara (Wednesday)',
  'Guruvasara (Thursday)',
  'Bhriguvasara (Friday)',
  'Sthiravasara (Saturday)',
  'Bhanuvasara (Sunday)',
];

const List<String> _ritus = [
  'Vasanta Ritu',
  'Grishma Ritu',
  'Varsha Ritu',
  'Sharad Ritu',
  'Hemanta Ritu',
  'Shishira Ritu',
];

/// Local sunrise and sunset in minutes from local midnight (NOAA approximation).
({int sunriseMin, int sunsetMin}) sunTimesMinutes(
    DateTime localDate, double lat, double lon, double tzHours) {
  const rad = math.pi / 180;
  final n = localDate
      .difference(DateTime(localDate.year, 1, 0))
      .inDays;
  final lngHour = lon / 15.0;

  double calc(bool rise) {
    final t = n + ((rise ? 6.0 : 18.0) - lngHour) / 24.0;
    final m = 0.9856 * t - 3.289;
    var l = _norm(m +
        1.916 * math.sin(m * rad) +
        0.020 * math.sin(2 * m * rad) +
        282.634);
    var ra = _norm(math.atan(0.91764 * math.tan(l * rad)) / rad);
    ra = (ra + ((l / 90).floor() * 90 - (ra / 90).floor() * 90)) / 15.0;
    final sinDec = 0.39782 * math.sin(l * rad);
    final cosDec = math.cos(math.asin(sinDec));
    final cosH = (math.cos(90.833 * rad) - sinDec * math.sin(lat * rad)) /
        (cosDec * math.cos(lat * rad));
    final clamped = cosH.clamp(-1.0, 1.0);
    final hDeg = math.acos(clamped) / rad;
    final h = (rise ? 360.0 - hDeg : hDeg) / 15.0;
    final bigT = h + ra - 0.06571 * t - 6.622;
    final ut = ((bigT - lngHour) % 24.0 + 24.0) % 24.0;
    final localHrs = ((ut + tzHours) % 24.0 + 24.0) % 24.0;
    return localHrs * 60.0;
  }

  return (sunriseMin: calc(true).round(), sunsetMin: calc(false).round());
}

String _fmtMin(int totalMinutes) {
  final m = ((totalMinutes % 1440) + 1440) % 1440;
  final h24 = m ~/ 60;
  final min = m % 60;
  final period = h24 >= 12 ? 'PM' : 'AM';
  final h12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
  return '$h12:${min.toString().padLeft(2, '0')} $period';
}

class DailyPanchangDetails {
  final String samvatsara;
  final String ayana;
  final String ritu;
  final String masa;
  final String paksha;
  final String tithi;
  final String vara;
  final String nakshatra;
  final String sunrise;
  final String sunset;
  final String rahuKalam;
  final String yamagandam;
  final String gulikaKalam;

  const DailyPanchangDetails({
    required this.samvatsara,
    required this.ayana,
    required this.ritu,
    required this.masa,
    required this.paksha,
    required this.tithi,
    required this.vara,
    required this.nakshatra,
    required this.sunrise,
    required this.sunset,
    required this.rahuKalam,
    required this.yamagandam,
    required this.gulikaKalam,
  });

  String sankalpamScript({String? gotram, String? city}) {
    final g = (gotram != null && gotram.trim().isNotEmpty)
        ? '${gotram.trim()} Gotrodbhavasya'
        : '[Your Gotram] Gotrodbhavasya';
    final loc = (city != null && city.trim().isNotEmpty)
        ? city.split(',').first.trim()
        : 'Bharata Deshe';
    return 'Shubhe Shobhane Muhurte, Adya Brahmanah Dvitiya Parardhe, '
        'Shveta Varaha Kalpe, Vaivasvata Manvantare, Kaliyuge Prathama Pade, '
        'Jambudvipe Bharata Varshe Bharata Khande ($loc Nagare), '
        '$samvatsara Nama Samvatsare, $ayana, $ritu, '
        '$masa Mase, $paksha, $tithi Punya Tithau, '
        '$vara Vasara Yuktayam, $nakshatra Nakshatra Yuktayam, '
        'Shubha Yoga Shubha Karana Evam Guna Visheshana Vishishtayam '
        'Asyam Shubha Tithau, $g mama upatta samasta durita kshaya dvara '
        'Shri Parameshvara prityartham...';
  }
}

/// Computes Rahu Kalam, Yamagandam, Gulika Kalam, and Sankalpam variables
/// for [day] at ([lat], [lon], [tzHours]).
DailyPanchangDetails computeDailyDetails(
  ScheduleDay day, {
  required CalendarSystem calendar,
  double lat = 13.0827,
  double lon = 80.2707,
  double tzHours = 5.5,
}) {
  final dt = DateTime.tryParse(day.date) ?? DateTime.now();
  // weekday: 1=Mon..7=Sun
  final wd = dt.weekday;
  final sun = sunTimesMinutes(dt, lat, lon, tzHours);
  final daySpan = (sun.sunsetMin - sun.sunriseMin).clamp(480, 960);
  final octant = daySpan / 8.0;

  String slot(int oneBasedOctant) {
    final s = (sun.sunriseMin + (oneBasedOctant - 1) * octant).round();
    final e = (sun.sunriseMin + oneBasedOctant * octant).round();
    return '${_fmtMin(s)} – ${_fmtMin(e)}';
  }

  // Octants indexed by Dart weekday (1=Mon..7=Sun)
  const rahuOct = [2, 7, 5, 6, 4, 3, 8];
  const yamaOct = [4, 3, 2, 1, 7, 6, 5];
  const gulikaOct = [6, 5, 4, 3, 2, 1, 7];

  // Vedic/Tamil year starts at Chithirai (mid-April)
  final vedicYear =
      (day.tamilMonth >= 9 && dt.month <= 4) ? dt.year - 1 : dt.year;
  final samvatsara = samvatsaras[(vedicYear - 1987) % 60];

  // Uttarayana: Thai(9)..Aani(2); Dakshinayana: Aadi(3)..Margazhi(8)
  final ayana = (day.tamilMonth >= 9 || day.tamilMonth <= 2)
      ? 'Uttarayane'
      : 'Dakshinayane';
  final ritu = _ritus[day.tamilMonth ~/ 2];
  final masa = monthsFor(calendar)[
      calendar == CalendarSystem.amantaLunar ? day.amantaMonth : day.tamilMonth];
  final paksha =
      day.tithi < 15 ? 'Shukla Pakshe' : 'Krishna Pakshe';
  final tithiName = day.tithi == 14
      ? 'Pournami'
      : day.tithi == 29
          ? 'Amavasai'
          : tithiNames[day.tithi % 15].split(' ').first;

  return DailyPanchangDetails(
    samvatsara: samvatsara,
    ayana: ayana,
    ritu: ritu,
    masa: masa,
    paksha: paksha,
    tithi: tithiName,
    vara: _varas[wd - 1],
    nakshatra: nakshatras[day.nakshatra],
    sunrise: _fmtMin(sun.sunriseMin),
    sunset: _fmtMin(sun.sunsetMin),
    rahuKalam: slot(rahuOct[wd - 1]),
    yamagandam: slot(yamaOct[wd - 1]),
    gulikaKalam: slot(gulikaOct[wd - 1]),
  );
}
