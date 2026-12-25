import { parsePlanets } from "./astrologyClient";
import {
  amantaMonth, generateSchedule, nakshatraFromMoon, prevailingNakshatra,
  sunriseUtc, tamilMonthFromSun, tithiIndex,
} from "./vedic";

describe("nakshatraFromMoon", () => {
  it("maps 0° to Ashwini pada 1, Mesha", () => {
    expect(nakshatraFromMoon(0)).toEqual({ nakshatra: 0, pada: 1, rashi: "Mesha" });
  });
  it("maps 359.9° to Revati pada 4, Meena", () => {
    expect(nakshatraFromMoon(359.9)).toEqual({ nakshatra: 26, pada: 4, rashi: "Meena" });
  });
  it("maps 45° to Rohini", () => {
    expect(nakshatraFromMoon(45).nakshatra).toBe(3);
  });
});

describe("prevailingNakshatra (most of the day)", () => {
  it("picks the star covering most of sunrise→sunrise", () => {
    // Boundary at 13.333°. Moon 10°→23°: 3.33° in Ashwini, 9.67° in Bharani.
    expect(prevailingNakshatra(10, 23).nakshatra).toBe(1);
  });
  it("keeps the sunrise star when it lasts longer", () => {
    expect(prevailingNakshatra(2, 15).nakshatra).toBe(0);
  });
  it("handles Revati→Ashwini wrap", () => {
    expect(prevailingNakshatra(350, 3).nakshatra).toBe(26);
    expect(prevailingNakshatra(357, 10).nakshatra).toBe(0);
  });
});

describe("months & tithi", () => {
  it("Tamil month from Sun", () => {
    expect(tamilMonthFromSun(5)).toBe(0); // Chithirai
    expect(tamilMonthFromSun(275)).toBe(9); // Thai
  });
  it("Amanta month: Sun in Meena at new moon → Chaitra", () => {
    expect(amantaMonth(335, 335)).toBe(0);
  });
  it("tithi", () => {
    expect(tithiIndex(0, 5)).toBe(0);
    expect(tithiIndex(0, 181)).toBe(15);
    expect(tithiIndex(0, 355)).toBe(29);
  });
});

describe("sunriseUtc", () => {
  it("Chennai sunrise ≈ 00:30–01:15 UTC", () => {
    const d = sunriseUtc(2026, 11, 8, 13.08, 80.27);
    const h = d.getUTCHours() + d.getUTCMinutes() / 60;
    expect(d.getUTCDate()).toBe(8);
    expect(h).toBeGreaterThan(0.4);
    expect(h).toBeLessThan(1.3);
  });
});

describe("parsePlanets", () => {
  it("reads nested array output", () => {
    const json = { output: [{ "0": { name: "Sun", fullDegree: 201.2 }, "1": { name: "Moon", fullDegree: 88.4 } }] };
    expect(parsePlanets(json)).toEqual({ sun: 201.2, moon: 88.4 });
  });
  it("reads keyed output", () => {
    const json = { output: { Sun: { fullDegree: 10 }, Moon: { fullDegree: 20 } } };
    expect(parsePlanets(json)).toEqual({ sun: 10, moon: 20 });
  });
});

describe("generateSchedule (45-day Tamil Nadu lookahead)", () => {
  it("produces 45 consecutive days with valid nakshatra and month indices", () => {
    const sched = generateSchedule(new Date("2026-11-17T04:00:00Z"), 45);
    expect(sched).toHaveLength(45);
    expect(sched[0].date).toBe("2026-11-17");
    expect(sched[0].tamilMonth).toBe(7); // Karthigai (mid-Nov)
    for (const d of sched) {
      expect(d.nakshatra).toBeGreaterThanOrEqual(0);
      expect(d.nakshatra).toBeLessThan(27);
      expect(d.tamilMonth).toBeGreaterThanOrEqual(0);
      expect(d.tamilMonth).toBeLessThan(12);
    }
  });
});
