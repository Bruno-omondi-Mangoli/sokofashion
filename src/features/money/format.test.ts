import { describe, expect, it } from 'vitest';
import { formatSigned } from './format';

describe('formatSigned', () => {
  it('formats a positive amount, zero and a loss', () => {
    expect(formatSigned(150000, 'KES', 2)).toBe('KES 1,500');
    expect(formatSigned(0, 'KES', 2)).toBe('KES 0');
    expect(formatSigned(-100000, 'KES', 2)).toBe('-KES 1,000');
  });
});
