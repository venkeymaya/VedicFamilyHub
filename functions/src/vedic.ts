/**
 * Pure Vedic calculation helpers (no I/O) — unit tested.
 * Index conventions match app/lib/core/vedic_data.dart.
 */

export const NAKSHATRAS = [
  "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
  "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni",
  "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha",
  "Jyeshtha", "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana",
  "Dhanishta", "Shatabhisha", "Purva Bhadrapada", "Uttara Bhadrapada", "Revati",
];

export const RASHIS = [
  "Mesha", "Vrishabha", "Mithuna", "Karka", "Simha", "Kanya",
  "Tula", "Vrishchika", "Dhanu", "Makara", "Kumbha", "Meena",
];

export const TAMIL_MONTHS = [
  "Chithirai", "Vaikasi", "Aani", "Aadi", "Avani", "Purattasi",
  "Aippasi", "Karthigai", "Margazhi", "Thai", "Maasi", "Panguni",
];

export const TITHI_NAMES = [
  "Prathamai", "Dwitiya", "Tritiya", "Chaturthi", "Panchami",
  "Shashthi", "Saptami", "Ashtami", "Navami", "Dashami",
  "Ekadashi", "Dwadashi", "Trayodashi", "Chaturdashi",
];

export function tithiLabel(index: number): string {
  if (index === 14) return "Shukla (Valarpirai) · Pournami";
  if (index === 29) return "Krishna (Theipirai) · Amavasai";
  const paksha = index < 15 ? "Shukla (Valarpirai)" : "Krishna (Theipirai)";
  return `${paksha} · ${TITHI_NAMES[index % 15]}`;
}

const SPAN = 360 / 27; // 13°20'

const norm = (d: number) => ((d % 360) + 360) % 360;

/** Moon sidereal longitude → nakshatra index, pada (1-4), rashi. */
export function nakshatraFromMoon(moonLon: number) {
  const l = norm(moonLon);
  const nakshatra = Math.floor(l / SPAN);
  const pada = Math.floor((l % SPAN) / (SPAN / 4)) + 1;
  const rashi = RASHIS[Math.floor(l / 30)];
  return { nakshatra, pada, rashi };
}

/** Tamil solar month index: Sun in Mesha = Chithirai (0). */
export function tamilMonthFromSun(sunLon: number): number {
  return Math.floor(norm(sunLon) / 30);
}

/**
 * Amanta lunar month index (0 = Chaitra). The month is named after the
 * rashi the Sun occupies at the preceding new moon: Sun in Meena → Chaitra.
 */
export function amantaMonth(sunLon: number, moonLon: number): number {
  const elong = norm(moonLon - sunLon);
  const daysSinceNewMoon = elong / 12.19;
  const sunAtNewMoon = norm(sunLon - daysSinceNewMoon * 0.9856);
  return (Math.floor(sunAtNewMoon / 30) + 1) % 12;
}

/** Tithi index 0..29 (0 = Shukla Pratipada, 14 = Purnima, 29 = Amavasya). */
export function tithiIndex(sunLon: number, moonLon: number): number {
  return Math.floor(norm(moonLon - sunLon) / 12);
}

/**
 * "Prevailing for most of the day" rule.
 * Given Moon longitude at sunrise and at next sunrise, linearly interpolate
 * the moments the Moon crosses nakshatra boundaries and return the nakshatra
 * that occupies the largest share of the sunrise→sunrise window.
 */
export function prevailingNakshatra(moonAtSunrise: number, moonAtNextSunrise: number) {
  const start = norm(moonAtSunrise);
  let travel = norm(moonAtNextSunrise) - start;
  if (travel < 0) travel += 360; // wrap past Revati→Ashwini
  if (travel === 0) return { nakshatra: Math.floor(start / SPAN), share: 1, segments: [] };

  const segments: { nakshatra: number; share: number }[] = [];
  let pos = start;
  const end = start + travel;
  while (pos < end - 1e-9) {
    const boundary = (Math.floor(pos / SPAN + 1e-9) + 1) * SPAN;
    const segEnd = Math.min(boundary, end);
    const idx = Math.floor(norm((pos + segEnd) / 2) / SPAN);
    segments.push({ nakshatra: idx, share: (segEnd - pos) / travel });
    pos = segEnd;
  }
  const best = segments.reduce((a, b) => (b.share > a.share ? b : a));
  return { nakshatra: best.nakshatra, share: best.share, segments };
}

/**
 * NOAA sunrise approximation. Returns sunrise as a UTC Date for the given
 * local calendar date at (lat, lon). Accurate to ~1-2 minutes, which is
 * sufficient for scheduling and the most-of-day rule.
 */
export function sunriseUtc(year: number, month: number, day: number, lat: number, lon: number): Date {
  const rad = Math.PI / 180;
  const N = Math.floor((Date.UTC(year, month - 1, day) - Date.UTC(year, 0, 0)) / 86400000);
  const lngHour = lon / 15;
  const t = N + (6 - lngHour) / 24;
  const M = 0.9856 * t - 3.289;
  let L = M + 1.916 * Math.sin(M * rad) + 0.02 * Math.sin(2 * M * rad) + 282.634;
  L = norm(L);
  let RA = Math.atan(0.91764 * Math.tan(L * rad)) / rad;
  RA = norm(RA);
  RA = RA + (Math.floor(L / 90) * 90 - Math.floor(RA / 90) * 90);
  RA /= 15;
  const sinDec = 0.39782 * Math.sin(L * rad);
  const cosDec = Math.cos(Math.asin(sinDec));
  const cosH = (Math.cos(90.833 * rad) - sinDec * Math.sin(lat * rad)) / (cosDec * Math.cos(lat * rad));
  const H = (360 - Math.acos(Math.max(-1, Math.min(1, cosH))) / rad) / 15;
  const T = H + RA - 0.06571 * t - 6.622;
  let UT = T - lngHour;
  UT = ((UT % 24) + 24) % 24;
  const base = Date.UTC(year, month - 1, day);
  let ms = base + UT * 3600000;
  // Ensure result falls on the requested local day (east longitudes roll back).
  if (lngHour > 0 && UT > 12) ms -= 86400000;
  return new Date(ms);
}

/** Local calendar date (Y/M/D) for a UTC instant and fixed tz offset. */
export function localDate(utc: Date, tzHours: number) {
  const d = new Date(utc.getTime() + tzHours * 3600000);
  return { year: d.getUTCFullYear(), month: d.getUTCMonth() + 1, day: d.getUTCDate() };
}

/**
 * High-accuracy sidereal (Lahiri) ecliptic longitudes of Sun and Moon (Meeus Ch. 25 & 47).
 * Used to pre-compute the 45-day Nakshatra & Tamil/Lunar month calendar without
 * exhausting external API quotas.
 */
export function sunMoonSidereal(utc: Date): { sun: number; moon: number } {
  const rad = Math.PI / 180;
  const sin = (deg: number) => Math.sin(deg * rad);
  const jd = utc.getTime() / 86400000 + 2440587.5;
  const T = (jd - 2451545.0) / 36525.0;

  // Lahiri Ayanamsha
  const ayanamsha = 23.853056 + 1.396042 * T;

  // Sun tropical longitude
  const L0 = 280.46646 + 36000.76983 * T;
  const M = 357.52911 + 35999.05029 * T;
  const C = (1.914602 - 0.004817 * T) * sin(M) + 0.019993 * sin(2 * M) + 0.000289 * sin(3 * M);
  const sunTrop = L0 + C;

  // Moon tropical longitude (principal Meeus periodic terms)
  const Lp = 218.3164477 + 481267.88123421 * T;
  const D = 297.8501921 + 445267.1114034 * T;
  const Mp = 134.9633964 + 477198.8675055 * T;
  const F = 93.2720950 + 483202.0175233 * T;
  const moonTrop = Lp
    + 6.288774 * sin(Mp)
    + 1.274027 * sin(2 * D - Mp)
    + 0.658314 * sin(2 * D)
    + 0.213618 * sin(2 * Mp)
    - 0.185116 * sin(M)
    - 0.114332 * sin(2 * F)
    + 0.058793 * sin(2 * D - 2 * Mp)
    + 0.057066 * sin(2 * D - M - Mp)
    + 0.053322 * sin(2 * D + Mp)
    + 0.045758 * sin(2 * D - M)
    - 0.040923 * sin(M - Mp)
    - 0.034720 * sin(D)
    - 0.030383 * sin(M + Mp)
    + 0.015327 * sin(2 * D - 2 * F);

  return {
    sun: norm(sunTrop - ayanamsha),
    moon: norm(moonTrop - ayanamsha),
  };
}

export interface ScheduleDay {
  offsetDays: number;
  date: string; // YYYY-MM-DD in local tz
  nakshatra: number;
  nakshatraShare: number;
  tithi: number;
  tamilMonth: number;
  amantaMonth: number;
  sunriseUtc: string;
}

/**
 * Generates an N-day (default 45) Panchang & prevailing-Nakshatra schedule
 * starting from `nowUtc` at `(lat, lon, tzHours)`.
 */
export function generateSchedule(
  nowUtc: Date,
  days = 45,
  lat = 13.0827, // Default: Chennai, Tamil Nadu
  lon = 80.2707,
  tzHours = 5.5,
): ScheduleDay[] {
  const out: ScheduleDay[] = [];
  for (let i = 0; i < days; i++) {
    const targetUtc = new Date(nowUtc.getTime() + i * 86400000);
    const { year, month, day } = localDate(targetUtc, tzHours);
    const nextUtc = new Date(targetUtc.getTime() + 86400000);
    const next = localDate(nextUtc, tzHours);

    const sr1 = sunriseUtc(year, month, day, lat, lon);
    const sr2 = sunriseUtc(next.year, next.month, next.day, lat, lon);

    const p1 = sunMoonSidereal(sr1);
    const p2 = sunMoonSidereal(sr2);
    const prev = prevailingNakshatra(p1.moon, p2.moon);

    const dateStr = `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
    out.push({
      offsetDays: i,
      date: dateStr,
      nakshatra: prev.nakshatra,
      nakshatraShare: Number(prev.share.toFixed(3)),
      tithi: tithiIndex(p1.sun, p1.moon),
      tamilMonth: tamilMonthFromSun(p1.sun),
      amantaMonth: amantaMonth(p1.sun, p1.moon),
      sunriseUtc: sr1.toISOString(),
    });
  }
  return out;
}
