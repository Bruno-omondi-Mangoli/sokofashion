export const MAX_DAYS_BACK = 400;
export const BACKDATE_DAYS = 7;

const DAY_PATTERN = /^\d{4}-\d{2}-\d{2}$/;

/* Today's date in Kenyan time, as YYYY-MM-DD. Kenya is 3 hours ahead of UTC and has no summer time. */
export function nairobiToday(now: Date = new Date()): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Nairobi',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
}

function toUtc(day: string): number | null {
  if (!DAY_PATTERN.test(day)) {
    return null;
  }
  const [year, month, date] = day.split('-').map(Number);
  const time = Date.UTC(year, month - 1, date);
  const back = new Date(time);
  if (
    back.getUTCFullYear() !== year ||
    back.getUTCMonth() !== month - 1 ||
    back.getUTCDate() !== date
  ) {
    return null;
  }
  return time;
}

export function isDay(text: string): boolean {
  return toUtc(text) !== null;
}

export function addDays(day: string, delta: number): string {
  const time = toUtc(day);
  if (time === null) {
    return day;
  }
  return new Date(time + delta * 86400000).toISOString().slice(0, 10);
}

/* Turns the date in the address into a safe date. Anything odd, future or too old becomes today. */
export function parseDay(text: string | undefined, today: string): string {
  if (!text || toUtc(text) === null) {
    return today;
  }
  if (text > today || text < addDays(today, -MAX_DAYS_BACK)) {
    return today;
  }
  return text;
}

export function dayLabel(day: string): string {
  const time = toUtc(day);
  if (time === null) {
    return day;
  }
  return new Date(time).toLocaleDateString('en-KE', {
    timeZone: 'UTC',
    weekday: 'short',
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  });
}
