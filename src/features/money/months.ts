const MONTH_PATTERN = /^(\d{4})-(\d{2})$/;

export const MAX_MONTHS_BACK = 24;

/* The first day of the month of a YYYY-MM-DD day */
export function monthStartOf(day: string): string {
  return `${day.slice(0, 7)}-01`;
}

/* Moves a first of the month forwards or backwards by whole months */
export function addMonths(monthStart: string, delta: number): string {
  const [year, month] = monthStart.split('-').map(Number);
  const index = year * 12 + (month - 1) + delta;
  const newYear = Math.floor(index / 12);
  const newMonth = (index % 12) + 1;
  return `${newYear}-${String(newMonth).padStart(2, '0')}-01`;
}

/* Turns the month in the address into a safe first of the month. Anything odd, future or too old becomes this month. */
export function parseMonth(text: string | undefined, today: string): string {
  const current = monthStartOf(today);
  if (!text) {
    return current;
  }
  const match = MONTH_PATTERN.exec(text);
  if (!match) {
    return current;
  }
  const month = Number(match[2]);
  if (month < 1 || month > 12) {
    return current;
  }
  const start = `${match[1]}-${match[2]}-01`;
  if (start > current || start < addMonths(current, -MAX_MONTHS_BACK)) {
    return current;
  }
  return start;
}

export function monthLabel(monthStart: string): string {
  const [year, month] = monthStart.split('-').map(Number);
  return new Date(Date.UTC(year, month - 1, 1)).toLocaleDateString('en-KE', {
    timeZone: 'UTC',
    month: 'long',
    year: 'numeric',
  });
}
