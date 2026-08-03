import type { Timestamp } from "firebase/firestore";

/** App-wide date format is dd/mm/yyyy (not the browser locale's default,
 * which on en-US would render mm/dd/yyyy and confuse everyone here) — so
 * every display formats manually rather than via toLocaleDateString(). */
export const DATE_FORMAT_HINT = "(dd/mm/yyyy)";

function pad(n: number): string {
  return n < 10 ? `0${n}` : `${n}`;
}

export function formatDate(date: Date): string {
  return `${pad(date.getDate())}/${pad(date.getMonth() + 1)}/${date.getFullYear()}`;
}

export function formatDateWithHint(date: Date): string {
  return `${formatDate(date)} ${DATE_FORMAT_HINT}`;
}

export function formatTime(date: Date): string {
  return `${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

export function formatDateTime(date: Date): string {
  return `${formatDate(date)} ${formatTime(date)}`;
}

export function formatDateTimeWithHint(date: Date): string {
  return `${formatDateTime(date)} ${DATE_FORMAT_HINT}`;
}

export function formatTimestamp(ts: Timestamp | null | undefined): string {
  return ts ? formatDate(ts.toDate()) : "—";
}

export function formatTimestampWithHint(ts: Timestamp | null | undefined): string {
  return ts ? formatDateWithHint(ts.toDate()) : "—";
}

export function formatTimestampDateTime(ts: Timestamp | null | undefined): string {
  return ts ? formatDateTime(ts.toDate()) : "—";
}
