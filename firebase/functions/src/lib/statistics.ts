import * as admin from "firebase-admin";

const MIN_BALLS_FOR_STRIKE_RATE = 12; // ~2 overs faced, avoids tiny-sample outliers
const MIN_BALLS_FOR_ECONOMY = 12;
const MIN_TIMES_OUT_FOR_AVERAGE = 3;
const TOP_N = 10;

interface LeaderboardEntry {
  playerId: string;
  value: number;
}

/**
 * Recomputes the `statistics/overall`, `statistics/{year}` (yearly),
 * `statistics/{year-month}` (monthly), and `statistics/{year-Www}`
 * (weekly, ISO week) snapshot docs for the match that just completed.
 * "Overall" reads directly from `players.stats` (career cumulative);
 * the period docs aggregate the `matchPlayerStats` per-match snapshots
 * within that window, since `players.stats` has no period breakdown.
 */
export async function recomputeStatistics(
  db: admin.firestore.Firestore,
  matchDate: Date
): Promise<void> {
  await recomputeOverall(db);

  const year = matchDate.getUTCFullYear();
  const month = matchDate.getUTCMonth() + 1;
  await recomputePeriod(db, "yearly", `${year}`, startOfYear(year), startOfYear(year + 1));
  await recomputePeriod(
    db,
    "monthly",
    `${year}-${String(month).padStart(2, "0")}`,
    startOfMonth(year, month),
    startOfMonth(month === 12 ? year + 1 : year, month === 12 ? 1 : month + 1)
  );

  const {weekStart, weekEnd, isoWeekKey} = isoWeekRange(matchDate);
  await recomputePeriod(db, "weekly", isoWeekKey, weekStart, weekEnd);
}

function startOfYear(year: number): Date {
  return new Date(Date.UTC(year, 0, 1));
}

function startOfMonth(year: number, month: number): Date {
  return new Date(Date.UTC(year, month - 1, 1));
}

/** ISO 8601 week (Monday-start), key formatted "YYYY-Www" e.g. "2026-W31". */
export function isoWeekRange(date: Date): {weekStart: Date; weekEnd: Date; isoWeekKey: string} {
  const d = new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
  const dayNum = d.getUTCDay() || 7; // Sunday=0 -> 7
  d.setUTCDate(d.getUTCDate() + 1 - dayNum); // back up to Monday
  const weekStart = new Date(d);
  const weekEnd = new Date(d);
  weekEnd.setUTCDate(weekEnd.getUTCDate() + 7);

  const isoYearAnchor = new Date(d);
  isoYearAnchor.setUTCDate(isoYearAnchor.getUTCDate() + 3); // Thursday of this week decides the ISO year
  const isoYear = isoYearAnchor.getUTCFullYear();
  const jan4 = new Date(Date.UTC(isoYear, 0, 4));
  const jan4DayNum = jan4.getUTCDay() || 7;
  const week1Monday = new Date(jan4);
  week1Monday.setUTCDate(jan4.getUTCDate() + 1 - jan4DayNum);
  const weekNumber =
    1 + Math.round((isoYearAnchor.getTime() - week1Monday.getTime()) / (7 * 86400000));

  return {
    weekStart,
    weekEnd,
    isoWeekKey: `${isoYear}-W${String(weekNumber).padStart(2, "0")}`,
  };
}

async function recomputeOverall(db: admin.firestore.Firestore): Promise<void> {
  const [mostRuns, mostWickets, mostSixes, mostFours, mostWins, mostMvp, mostTurfPaid, pendingTurfAmount] =
    await Promise.all([
      topPlayersBy(db, "stats.runs"),
      topPlayersBy(db, "stats.wickets"),
      topPlayersBy(db, "stats.sixes"),
      topPlayersBy(db, "stats.fours"),
      topPlayersBy(db, "stats.matchesWon"),
      topPlayersBy(db, "stats.playerOfMatchCount"),
      topPlayersBy(db, "turf.totalPaid"),
      topPlayersBy(db, "turf.pendingAmount"),
    ]);

  const qualifiedForRate = await db
    .collection("players")
    .where("stats.ballsFaced", ">=", MIN_BALLS_FOR_STRIKE_RATE)
    .orderBy("stats.ballsFaced")
    .orderBy("stats.strikeRate", "desc")
    .limit(TOP_N)
    .get();
  const bestStrikeRate = qualifiedForRate.docs.map((d) => ({
    playerId: d.id,
    value: d.data().stats.strikeRate,
  }));

  const qualifiedForEconomy = await db
    .collection("players")
    .where("stats.ballsBowled", ">=", MIN_BALLS_FOR_ECONOMY)
    .orderBy("stats.ballsBowled")
    .orderBy("stats.economy")
    .limit(TOP_N)
    .get();
  const bestEconomy = qualifiedForEconomy.docs.map((d) => ({
    playerId: d.id,
    value: d.data().stats.economy,
  }));

  const qualifiedForAverage = await db
    .collection("players")
    .where("stats.timesOut", ">=", MIN_TIMES_OUT_FOR_AVERAGE)
    .orderBy("stats.timesOut")
    .orderBy("stats.average", "desc")
    .limit(TOP_N)
    .get();
  const highestAverage = qualifiedForAverage.docs.map((d) => ({
    playerId: d.id,
    value: d.data().stats.average,
  }));

  const turfAgg = await db.collection("players").get();
  let turfPaidTotal = 0;
  let turfPendingTotal = 0;
  turfAgg.docs.forEach((d) => {
    turfPaidTotal += d.data().turf?.totalPaid ?? 0;
    turfPendingTotal += d.data().turf?.pendingAmount ?? 0;
  });

  await db.collection("statistics").doc("overall").set(
    {
      period: "overall",
      periodKey: "overall",
      mostRuns,
      mostWickets,
      mostSixes,
      mostFours,
      mostWins,
      mostMvp,
      bestStrikeRate,
      bestEconomy,
      highestAverage,
      mostTurfPaid,
      pendingTurfAmount,
      orangeCap: mostRuns[0] ? {playerId: mostRuns[0].playerId, runs: mostRuns[0].value} : null,
      purpleCap: mostWickets[0]
        ? {playerId: mostWickets[0].playerId, wickets: mostWickets[0].value}
        : null,
      turfPaidTotal,
      turfPendingTotal,
      computedAt: admin.firestore.FieldValue.serverTimestamp(),
    },
    {merge: true}
  );
}

async function topPlayersBy(
  db: admin.firestore.Firestore,
  field: string
): Promise<LeaderboardEntry[]> {
  const snap = await db
    .collection("players")
    .orderBy(field, "desc")
    .limit(TOP_N)
    .get();
  return snap.docs.map((d) => {
    const parts = field.split(".");
    let value: unknown = d.data();
    for (const part of parts) value = (value as Record<string, unknown>)?.[part];
    return {playerId: d.id, value: (value as number) ?? 0};
  });
}

async function recomputePeriod(
  db: admin.firestore.Firestore,
  period: "yearly" | "monthly" | "weekly",
  periodKey: string,
  from: Date,
  to: Date
): Promise<void> {
  const snap = await db
    .collection("matchPlayerStats")
    .where("matchDate", ">=", admin.firestore.Timestamp.fromDate(from))
    .where("matchDate", "<", admin.firestore.Timestamp.fromDate(to))
    .get();

  const totals = new Map<
    string,
    {runs: number; wickets: number; sixes: number; fours: number; wins: number; mvp: number}
  >();
  snap.docs.forEach((d) => {
    const row = d.data();
    const t = totals.get(row.playerId) ?? {
      runs: 0,
      wickets: 0,
      sixes: 0,
      fours: 0,
      wins: 0,
      mvp: 0,
    };
    t.runs += row.runs ?? 0;
    t.wickets += row.wickets ?? 0;
    t.sixes += row.sixes ?? 0;
    t.fours += row.fours ?? 0;
    t.wins += row.won ? 1 : 0;
    t.mvp += row.wasMvp ? 1 : 0;
    totals.set(row.playerId, t);
  });

  const rank = (key: "runs" | "wickets" | "sixes" | "fours" | "wins" | "mvp"): LeaderboardEntry[] =>
    Array.from(totals.entries())
      .map(([playerId, t]) => ({playerId, value: t[key]}))
      .sort((a, b) => b.value - a.value)
      .slice(0, TOP_N);

  await db
    .collection("statistics")
    .doc(periodKey)
    .set(
      {
        period,
        periodKey,
        mostRuns: rank("runs"),
        mostWickets: rank("wickets"),
        mostSixes: rank("sixes"),
        mostFours: rank("fours"),
        mostWins: rank("wins"),
        mostMvp: rank("mvp"),
        computedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      {merge: true}
    );
}
