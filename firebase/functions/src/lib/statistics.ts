import * as admin from "firebase-admin";

const MIN_BALLS_FOR_STRIKE_RATE = 12; // ~2 overs faced, avoids tiny-sample outliers
const MIN_BALLS_FOR_ECONOMY = 12;
const TOP_N = 10;

interface LeaderboardEntry {
  playerId: string;
  value: number;
}

/**
 * Recomputes the `statistics/overall`, `statistics/{year}`, and
 * `statistics/{year-month}` snapshot docs for the match that just
 * completed. "Overall" reads directly from `players.stats` (career
 * cumulative); yearly/monthly aggregate the `matchPlayerStats` per-match
 * snapshots within that period, since `players.stats` has no period
 * breakdown.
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
}

function startOfYear(year: number): Date {
  return new Date(Date.UTC(year, 0, 1));
}

function startOfMonth(year: number, month: number): Date {
  return new Date(Date.UTC(year, month - 1, 1));
}

async function recomputeOverall(db: admin.firestore.Firestore): Promise<void> {
  const [mostRuns, mostWickets, mostSixes, mostFours] = await Promise.all([
    topPlayersBy(db, "stats.runs"),
    topPlayersBy(db, "stats.wickets"),
    topPlayersBy(db, "stats.sixes"),
    topPlayersBy(db, "stats.fours"),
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
      bestStrikeRate,
      bestEconomy,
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
  period: "yearly" | "monthly",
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
    {runs: number; wickets: number; sixes: number; fours: number; wins: number}
  >();
  snap.docs.forEach((d) => {
    const row = d.data();
    const t = totals.get(row.playerId) ?? {
      runs: 0,
      wickets: 0,
      sixes: 0,
      fours: 0,
      wins: 0,
    };
    t.runs += row.runs ?? 0;
    t.wickets += row.wickets ?? 0;
    t.sixes += row.sixes ?? 0;
    t.fours += row.fours ?? 0;
    t.wins += row.won ? 1 : 0;
    totals.set(row.playerId, t);
  });

  const rank = (key: "runs" | "wickets" | "sixes" | "fours"): LeaderboardEntry[] =>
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
        computedAt: admin.firestore.FieldValue.serverTimestamp(),
      },
      {merge: true}
    );
}
