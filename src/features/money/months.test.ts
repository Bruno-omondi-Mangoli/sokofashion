import { describe, expect, it } from 'vitest';
import { addMonths, monthLabel, monthStartOf, parseMonth } from './months';

describe('monthStartOf', () => {
  it('gives the first day of the month', () => {
    expect(monthStartOf('2026-12-13')).toBe('2026-12-01');
  });
});

describe('addMonths', () => {
  it('moves across a year end in both directions', () => {
    expect(addMonths('2026-12-01', 1)).toBe('2027-01-01');
    expect(addMonths('2026-01-01', -1)).toBe('2025-12-01');
    expect(addMonths('2026-12-01', -24)).toBe('2024-12-01');
  });
});

describe('parseMonth', () => {
  const today = '2026-12-13';

  it('accepts this month and an earlier month', () => {
    expect(parseMonth('2026-12', today)).toBe('2026-12-01');
    expect(parseMonth('2026-05', today)).toBe('2026-05-01');
    expect(parseMonth('2024-12', today)).toBe('2024-12-01');
  });

  it('falls back to this month for odd, future or too old text', () => {
    for (const bad of [
      undefined,
      '',
      'nope',
      '2026-13',
      '2026-00',
      '2027-01',
      '2024-11',
      '2026-12-01',
      '26-12',
    ]) {
      expect(parseMonth(bad, today)).toBe('2026-12-01');
    }
  });
});

describe('monthLabel', () => {
  it('names the month and the year', () => {
    expect(monthLabel('2026-12-01')).toContain('2026');
  });
});
