import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { defineSecret } from "firebase-functions/params";
import { onDocumentCreated } from "firebase-functions/v2/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { logger } from "firebase-functions/v2";

import { fetchLongitudes } from "./astrologyClient";
import {
  NAKSHATRAS, TAMIL_MONTHS, amantaMonth, generateSchedule, localDate,
  nakshatraFromMoon, prevailingNakshatra, sunriseUtc, tamilMonthFromSun,
  tithiIndex, tithiLabel,
} from "./vedic";

initializeApp();
const db = getFirestore();

const ASTRO_KEY = defineSecret("ASTRO_API_KEY");
const REGION = "asia-south1";

const requireAuth = (uid?: string) => {
  if (!uid) throw new HttpsError("unauthenticated", "Sign in required");
  return uid;
};

// ---------------------------------------------------------------------------
// Onboarding: DOB + time + place → Janma Nakshatra
// ---------------------------------------------------------------------------
export const resolveNakshatra = onCall(
  { region: REGION, secrets: [ASTRO_KEY] },
  async (req) => {
    requireAuth(req.auth?.uid);
    const { year, month, day, hour, minute, lat, lon, tz } = req.data ?? {};
    if ([year, month, day, hour, minute, lat, lon, tz].some((v) => typeof v !== "number")) {
      throw new HttpsError("invalid-argument", "year, month, day, hour, minute, lat, lon, tz required");
    }
    const { sun, moon } = await fetchLongitudes(
      ASTRO_KEY.value(), { year, month, day, hour, minute }, lat, lon, tz);
    const r = nakshatraFromMoon(moon);
    return {
      ...r,
      nakshatraName: NAKSHATRAS[r.nakshatra],
      moonLongitude: moon,
      tamilMonth: tamilMonthFromSun(sun),
      amantaMonth: amantaMonth(sun, moon),
    };
  });

// ---------------------------------------------------------------------------
// City search (Open-Meteo Geocoding — no API key required)
// ---------------------------------------------------------------------------
function tzOffsetHours(timeZone: string): number {
  const now = new Date();
  const utc = new Date(now.toLocaleString("en-US", { timeZone: "UTC" }));
  const local = new Date(now.toLocaleString("en-US", { timeZone }));
  return (local.getTime() - utc.getTime()) / 3600000;
}

export const searchPlaces = onCall({ region: REGION }, async (req) => {
  requireAuth(req.auth?.uid);
  const query = String(req.data?.query ?? "").trim();
  if (query.length < 3) return { results: [] };

  const url = `https://geocoding-api.open-meteo.com/v1/search?name=${encodeURIComponent(query)}&count=5&language=en&format=json`;
  const data = await fetch(url).then((r) => r.json()) as any;
  const results = (data.results ?? []).map((pl: any) => {
    const parts = [pl.name, pl.admin1, pl.country].filter(Boolean);
    const tz = pl.timezone ? tzOffsetHours(pl.timezone) : Math.round(pl.longitude / 15);
    return { name: parts.join(", "), lat: pl.latitude, lon: pl.longitude, tz };
  });
  return { results };
});

// ---------------------------------------------------------------------------
// Family join via 6-digit code
// ---------------------------------------------------------------------------
export const joinFamily = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req.auth?.uid);
  const code = String(req.data?.code ?? "");
  if (!/^\d{6}$/.test(code)) throw new HttpsError("invalid-argument", "Invalid code");
  const snap = await db.collection("families").where("inviteCode", "==", code).limit(1).get();
  if (snap.empty) throw new HttpsError("not-found", "No family with that code");
  const fam = snap.docs[0];
  await fam.ref.update({ memberUids: FieldValue.arrayUnion(uid) });
  await db.doc(`users/${uid}`).set({ familyIds: FieldValue.arrayUnion(fam.id) }, { merge: true });
  return { familyId: fam.id };
});

// ---------------------------------------------------------------------------
// Daily star check — runs every 30 min; processes each family once per day
// shortly after local sunrise.
// ---------------------------------------------------------------------------
interface DayPanchang {
  date: string;
  nakshatra: number;
  nakshatraShare: number;
  tithi: number;
  tamilMonth: number;
  amantaMonth: number;
  sunriseUtc: string;
}

/** Compute (and cache per ~11km grid cell) the day's prevailing star. */
async function computeDay(apiKey: string, lat: number, lon: number, tz: number, now: Date): Promise<DayPanchang> {
  const { year, month, day } = localDate(now, tz);
  const date = `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
  const cacheId = `${date}_${lat.toFixed(1)}_${lon.toFixed(1)}`;
  const cacheRef = db.doc(`panchangCache/${cacheId}`);
  const cached = await cacheRef.get();
  if (cached.exists) return cached.data() as DayPanchang;

  const sr = sunriseUtc(year, month, day, lat, lon);
  const nextDay = localDate(new Date(sr.getTime() + 36 * 3600000), tz);
  const sr2 = sunriseUtc(nextDay.year, nextDay.month, nextDay.day, lat, lon);

  const toLocal = (d: Date) => {
    const l = new Date(d.getTime() + tz * 3600000);
    return { year: l.getUTCFullYear(), month: l.getUTCMonth() + 1, day: l.getUTCDate(),
      hour: l.getUTCHours(), minute: l.getUTCMinutes() };
  };
  const [a, b] = await Promise.all([
    fetchLongitudes(apiKey, toLocal(sr), lat, lon, tz),
    fetchLongitudes(apiKey, toLocal(sr2), lat, lon, tz),
  ]);
  const prev = prevailingNakshatra(a.moon, b.moon);
  const result: DayPanchang = {
    date,
    nakshatra: prev.nakshatra,
    nakshatraShare: prev.share,
    tithi: tithiIndex(a.sun, a.moon),
    tamilMonth: tamilMonthFromSun(a.sun),
    amantaMonth: amantaMonth(a.sun, a.moon),
    sunriseUtc: sr.toISOString(),
  };
  await cacheRef.set(result);
  return result;
}

export const dailyStarCheck = onSchedule(
  { region: REGION, schedule: "every 30 minutes", secrets: [ASTRO_KEY], timeoutSeconds: 540 },
  async () => {
    const now = new Date();
    const families = await db.collection("families").get();

    for (const fam of families.docs) {
      try {
        const f = fam.data();
        const loc = f.location;
        if (!loc) continue;
        const { year, month, day } = localDate(now, loc.tz);
        const date = `${year}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;

        const dailyRef = db.doc(`families/${fam.id}/daily/today`);
        const daily = await dailyRef.get();
        if (daily.exists && daily.data()?.date === date) continue; // already done today

        const sr = sunriseUtc(year, month, day, loc.lat, loc.lon);
        if (now < sr) continue; // wait for sunrise

        const schedule45 = generateSchedule(now, 45, loc.lat, loc.lon, loc.tz);
        let p = schedule45[0];
        try {
          p = { ...schedule45[0], ...(await computeDay(ASTRO_KEY.value(), loc.lat, loc.lon, loc.tz, now)) };
          schedule45[0] = p;
        } catch (apiErr) {
          logger.warn(`Astrology API fallback to ephemeris for ${fam.id}`, apiErr);
        }
        await dailyRef.set({ ...p, schedule45, processedAt: FieldValue.serverTimestamp() });

        const allMembersSnap = await fam.ref.collection("members").get();
        const allMembers = allMembersSnap.docs.map((d) => d.data());
        if (!allMembers.length) continue;

        const users = await Promise.all(
          (f.memberUids as string[]).map((u) => db.doc(`users/${u}`).get()));
        // Deduplicate tokens across family members.
        const tokens = Array.from(new Set(
          users.flatMap((u) => (u.data()?.fcmTokens as string[]) ?? []),
        ));
        if (!tokens.length) continue;

        const alertOffsets: number[] = Array.isArray(f.alertOffsets) ? f.alertOffsets : [0, 1, 7, 30];
        const famLabel = f.name ? `[${f.name}] ` : "";

        for (const offset of alertOffsets) {
          const targetDay = schedule45[offset];
          if (!targetDay) continue;
          const targetMonth = f.calendar === "amantaLunar" ? targetDay.amantaMonth : targetDay.tamilMonth;

          const sendFamilyAlert = async (title: string, body: string, type: string) => {
            const resp = await getMessaging().sendEachForMulticast({
              tokens,
              notification: { title, body },
              data: { familyId: fam.id, type, offsetDays: String(offset) },
              android: { priority: "high" },
              apns: { payload: { aps: { sound: "default" } } },
            });
            const dead = resp.responses
              .map((r, i) => (!r.success &&
                r.error?.code === "messaging/registration-token-not-registered" ? tokens[i] : null))
              .filter(Boolean) as string[];
            if (dead.length) {
              await Promise.all(users.map((u) =>
                u.ref.update({ fcmTokens: FieldValue.arrayRemove(...dead) })));
            }
          };

          // 1. Star Birthdays (Month + Nakshatra, living members only)
          const starCelebrants = allMembers.filter((m) =>
            !m.isDeceased &&
            m.janmaNakshatra === targetDay.nakshatra &&
            m.hinduMonth === targetMonth);
          if (starCelebrants.length) {
            const names = starCelebrants.map((m) => m.name).join(", ");
            const starName = NAKSHATRAS[targetDay.nakshatra];
            const monthName = TAMIL_MONTHS[targetDay.tamilMonth];
            let title = `🪔 ${famLabel}Star Birthday: ${names}`;
            let body = `Today is ${starName} in ${monthName}. Send your wishes to the family!`;
            if (offset === 1) {
              title = `⏰ ${famLabel}Tomorrow: ${names}'s Star Birthday`;
              body = `${starName} (${monthName}) is tomorrow (${targetDay.date}). Get ready to wish!`;
            } else if (offset === 7) {
              title = `📅 ${famLabel}In 1 Week: ${names}'s Star Birthday`;
              body = `${names}'s ${starName} birthday falls on ${targetDay.date} (${monthName}).`;
            } else if (offset > 1) {
              title = `🗓️ ${famLabel}In ${offset} Days: ${names}'s Star Birthday`;
              body = `${names}'s ${starName} birthday falls on ${targetDay.date} (${monthName}).`;
            }
            await sendFamilyAlert(title, body, "star_birthday");
          }

          // 2. Gregorian DOB Birthdays (living members only)
          const [, tMon, tDay] = targetDay.date.split("-").map(Number);
          const dobCelebrants = allMembers.filter((m) => {
            if (m.isDeceased || !m.dob) return false;
            const d = new Date(m.dob);
            return !isNaN(d.getTime()) && (d.getMonth() + 1) === tMon && d.getDate() === tDay;
          });
          if (dobCelebrants.length) {
            const names = dobCelebrants.map((m) => m.name).join(", ");
            let title = `🎂 ${famLabel}Birthday: ${names}`;
            let body = `Today (${targetDay.date}) is ${names}'s birthday. Send your wishes!`;
            if (offset === 1) {
              title = `🎂 ${famLabel}Tomorrow: ${names}'s Birthday`;
              body = `${names}'s birthday is tomorrow (${targetDay.date}).`;
            } else if (offset > 1) {
              title = `🎂 ${famLabel}In ${offset} Days: ${names}'s Birthday`;
              body = `${names}'s birthday is on ${targetDay.date}.`;
            }
            await sendFamilyAlert(title, body, "dob_birthday");
          }

          // 3. Thithi Alerts (Month + Paksha + Tithi)
          const thithiMatches = allMembers.filter((m) =>
            typeof m.thithi === "number" &&
            m.thithi === targetDay.tithi &&
            (m.thithiMonth ?? m.hinduMonth) === targetMonth);
          if (thithiMatches.length) {
            const names = thithiMatches.map((m) => m.name).join(", ");
            const tStr = tithiLabel(targetDay.tithi);
            const monthName = TAMIL_MONTHS[targetDay.tamilMonth];
            let title = `🕉️ ${famLabel}Thithi Today: ${names}`;
            let body = `${monthName} · ${tStr} (${targetDay.date}).`;
            if (offset === 1) {
              title = `🕉️ ${famLabel}Thithi Tomorrow: ${names}`;
              body = `${monthName} · ${tStr} falls tomorrow (${targetDay.date}).`;
            } else if (offset > 1) {
              title = `🕉️ ${famLabel}Thithi in ${offset} Days: ${names}`;
              body = `${monthName} · ${tStr} falls on ${targetDay.date}.`;
            }
            await sendFamilyAlert(title, body, "thithi_alert");
          }
        }
      } catch (e) {
        logger.error(`Family ${fam.id} failed`, e);
      }
    }
  });

// ---------------------------------------------------------------------------
// Leave family / delete account
// ---------------------------------------------------------------------------
async function removeUserFromFamily(uid: string, familyId: string) {
  const ref = db.doc(`families/${familyId}`);
  const snap = await ref.get();
  if (!snap.exists) return;
  const remaining = ((snap.data()?.memberUids as string[]) ?? []).filter((u) => u !== uid);
  if (remaining.length === 0) {
    await db.recursiveDelete(ref); // last one out: remove the family and its data
    return;
  }
  const update: Record<string, unknown> = { memberUids: remaining };
  if (snap.data()?.ownerUid === uid) update.ownerUid = remaining[0];
  await ref.update(update);
}

export const leaveFamily = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req.auth?.uid);
  const familyId = String(req.data?.familyId ?? "");
  if (!familyId) throw new HttpsError("invalid-argument", "familyId required");
  await removeUserFromFamily(uid, familyId);
  await db.doc(`users/${uid}`).set({ familyIds: FieldValue.arrayRemove(familyId) }, { merge: true });
  return { ok: true };
});

export const deleteAccount = onCall({ region: REGION }, async (req) => {
  const uid = requireAuth(req.auth?.uid);
  const fams = await db.collection("families").where("memberUids", "array-contains", uid).get();
  for (const f of fams.docs) await removeUserFromFamily(uid, f.id);
  await db.doc(`users/${uid}`).delete();
  await getAuth().deleteUser(uid);
  return { ok: true };
});

// ---------------------------------------------------------------------------
// Wish board: notify the rest of the family when someone posts
// ---------------------------------------------------------------------------
export const onWishCreated = onDocumentCreated(
  { document: "families/{familyId}/wishes/{wishId}", region: REGION },
  async (event) => {
    const w = event.data?.data();
    if (!w) return;
    const famSnap = await db.doc(`families/${event.params.familyId}`).get();
    const fam = famSnap.data();
    if (!fam) return;

    const recipients = ((fam.memberUids as string[]) ?? []).filter((u) => u !== w.authorUid);
    const users = await Promise.all(recipients.map((u) => db.doc(`users/${u}`).get()));
    const tokens = Array.from(new Set(users.flatMap((u) => (u.data()?.fcmTokens as string[]) ?? [])));
    if (!tokens.length) return;

    const text = String(w.text ?? "");
    const to = w.forMemberName ? ` for ${w.forMemberName}` : "";
    const resp = await getMessaging().sendEachForMulticast({
      tokens,
      notification: {
        title: `🙏 [${fam.name ?? "Family"}] ${w.authorName ?? "Someone"} sent a wish${to}`,
        body: text.length > 120 ? `${text.slice(0, 117)}…` : text,
      },
      data: { familyId: event.params.familyId, type: "wish" },
      android: { priority: "high" },
    });
    const dead = resp.responses
      .map((r, i) => (!r.success &&
        r.error?.code === "messaging/registration-token-not-registered" ? tokens[i] : null))
      .filter(Boolean) as string[];
    if (dead.length) {
      await Promise.all(users.map((u) =>
        u.exists ? u.ref.update({ fcmTokens: FieldValue.arrayRemove(...dead) }) : null));
    }
  });
