// Computes the same period-key format the Cloud Function
// (firebase/functions/src/lib/statistics.ts) uses for `statistics/{docId}`
// doc IDs — TypeScript port of mobile's PeriodKey (dart), which itself
// must stay in sync with the TS Cloud Function implementation.

export const OVERALL = "overall";

export function yearly(date: Date): string {
  return `${date.getFullYear()}`;
}

export function monthly(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`;
}

/** ISO 8601 week (Monday-start), e.g. "2026-W31". */
export function weekly(date: Date): string {
  const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
  const dayNum = d.getUTCDay() === 0 ? 7 : d.getUTCDay(); // Monday=1..Sunday=7
  const thursday = new Date(d);
  thursday.setUTCDate(d.getUTCDate() + (4 - dayNum));
  const isoYear = thursday.getUTCFullYear();
  const jan4 = new Date(Date.UTC(isoYear, 0, 4));
  const jan4DayNum = jan4.getUTCDay() === 0 ? 7 : jan4.getUTCDay();
  const week1Monday = new Date(jan4);
  week1Monday.setUTCDate(jan4.getUTCDate() - (jan4DayNum - 1));
  const weekNumber = 1 + Math.round((thursday.getTime() - week1Monday.getTime()) / (7 * 86400000));
  return `${isoYear}-W${String(weekNumber).padStart(2, "0")}`;
}

export function currentWeekly(): string {
  return weekly(new Date());
}
export function currentMonthly(): string {
  return monthly(new Date());
}
export function currentYearly(): string {
  return yearly(new Date());
}
