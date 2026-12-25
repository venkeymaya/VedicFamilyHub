/**
 * Thin client for Free Astrology API (https://freeastrologyapi.com).
 * We only need sidereal (Lahiri) longitudes of Sun & Moon — everything else
 * (nakshatra, pada, tithi, month, most-of-day) is derived in vedic.ts.
 *
 * NOTE: verify the response shape against your API plan's docs; the parser
 * below accepts both the array-of-objects and keyed-object variants.
 */

const BASE = process.env.ASTRO_API_BASE ?? "https://json.freeastrologyapi.com";

export interface Longitudes { sun: number; moon: number; }

export async function fetchLongitudes(
  apiKey: string,
  localTime: { year: number; month: number; day: number; hour: number; minute: number },
  lat: number, lon: number, tz: number,
): Promise<Longitudes> {
  const res = await fetch(`${BASE}/planets`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "x-api-key": apiKey },
    body: JSON.stringify({
      year: localTime.year,
      month: localTime.month,
      date: localTime.day,
      hours: localTime.hour,
      minutes: localTime.minute,
      seconds: 0,
      latitude: lat,
      longitude: lon,
      timezone: tz,
      settings: { observation_point: "topocentric", ayanamsha: "lahiri" },
    }),
  });
  if (!res.ok) throw new Error(`Astrology API ${res.status}: ${await res.text()}`);
  return parsePlanets(await res.json());
}

export function parsePlanets(json: any): Longitudes {
  // Flatten any nesting: output may be [ {...}, {...} ] or { "0": {...} } etc.
  const found: Record<string, number> = {};
  const visit = (node: any, key?: string) => {
    if (!node || typeof node !== "object") return;
    const name = (node.name ?? key ?? "").toString().toLowerCase();
    const deg = node.fullDegree ?? node.full_degree ?? node.longitude;
    if ((name === "sun" || name === "moon") && typeof deg === "number") found[name] = deg;
    for (const [k, v] of Object.entries(node)) visit(v, k);
  };
  visit(json);
  if (found.sun === undefined || found.moon === undefined) {
    throw new Error("Could not find Sun/Moon longitudes in API response");
  }
  return { sun: found.sun, moon: found.moon };
}
