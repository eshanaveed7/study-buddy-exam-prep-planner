// Small helpers for showing dates, difficulty and status in the pages.
export const DIFFICULTY = { 1: "Easy", 2: "Medium", 3: "Hard" };
export const STATUS_CLASS = { Weak: "weak", Average: "mid", Strong: "good", "Not attempted": "muted" };

const pad = (n) => String(n).padStart(2, "0");

// A Date as "2026-12-10" (local time)
export function toISO(date) {
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`;
}

// "2026-12-10" as "10 Dec 2026"
export function formatDate(iso) {
  if (!iso) return "-";
  return new Date(`${iso}T00:00:00`).toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" });
}

// Days until an exam, in words
export function daysText(n) {
  if (n === 0) return "Today";
  if (n === 1) return "Tomorrow";
  if (n > 1) return `in ${n} days`;
  if (n === -1) return "Yesterday";
  return `${-n} days ago`;
}

// "2026-11-18T18:00:00" as "18 Nov 2026, 18:00"
export function formatDateTime(value) {
  if (!value) return "-";
  return new Date(value).toLocaleString("en-GB", { dateStyle: "medium", timeStyle: "short" });
}

// "2026-12-02" as "Wed 2 Dec"
export function formatDay(iso) {
  return new Date(`${iso}T00:00:00`).toLocaleDateString("en-GB", { weekday: "short", day: "numeric", month: "short" });
}

// The Monday of the week of a date, as "2026-11-30" (weeks start on Monday)
export function mondayOf(date) {
  const copy = new Date(date);
  copy.setDate(copy.getDate() - ((copy.getDay() + 6) % 7));
  return toISO(copy);
}

export const OPTION_LETTERS = ["A", "B", "C", "D"];
// The text of option A, B, C or D of a question
export const optionText = (question, letter) => question[`option_${letter.toLowerCase()}`];
