import { describe, expect, it } from 'vitest';
import { addDays, dayLabel, isDay, nairobiToday, parseDay } from './dates';

describe('nairobiToday', () => {
  it('uses Kenyan time, three hours ahead of UTC', () => {
    expect(nairobiToday(new Date('2026-11-24T20:59:00Z'))).toBe('2026-11-24');
    expect(nairobiToday(new Date('2026-11-24T21:00:00Z'))).toBe('2026-11-25');
  });
});

describe('addDays', () => {
  it('crosses month ends in both directions', () => {
    expect(addDays('2026-11-30', 1)).toBe('2026-12-01');
    expect(addDays('2026-03-01', -1)).toBe('2026-02-28');
  });
  it('leaves a bad date alone', () => {
    expect(addDays('nonsense', 3)).toBe('nonsense');
  });
});

describe('isDay', () => {
  it('accepts real dates only', () => {
    expect(isDay('2026-11-24')).toBe(true);
    expect(isDay('2026-02-30')).toBe(false);
    expect(isDay('24-11-2026')).toBe(false);
  });
});

describe('parseDay', () => {
  const today = '2026-11-24';
  it('keeps a good date', () => {
    expect(parseDay('2026-11-20', today)).toBe('2026-11-20');
  });
  it('turns nothing, junk, impossible, future and very old dates into today', () => {
    for (const bad of [undefined, '', "x' or '1'='1", '2026-02-30', '2026-12-01', '2024-01-01']) {
      expect(parseDay(bad, today)).toBe(today);
    }
  });
});

describe('dayLabel', () => {
  it('writes the date in words', () => {
    expect(dayLabel('2026-11-24')).toMatch(/Nov/);
    expect(dayLabel('2026-11-24')).toMatch(/2026/);
  });
});
