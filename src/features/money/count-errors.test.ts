import { describe, expect, it } from 'vitest';
import { closingCountProblem, countProblemMessage } from './count-errors';

describe('closingCountProblem', () => {
  it('maps the database codes', () => {
    expect(closingCountProblem('42501')).toBe('denied');
    expect(closingCountProblem('22023')).toBe('countinvalid');
    expect(closingCountProblem('SF002')).toBe('unavailable');
    expect(closingCountProblem('SF021')).toBe('countlimit');
    expect(closingCountProblem('XX000')).toBe('failed');
    expect(closingCountProblem(undefined)).toBe('failed');
  });
});

describe('countProblemMessage', () => {
  it('has a message for the M-Pesa format problem', () => {
    expect(countProblemMessage('mpesaformat')).toContain('M-Pesa');
  });

  it('gives nothing for an unknown or missing key', () => {
    expect(countProblemMessage('nope')).toBeNull();
    expect(countProblemMessage(undefined)).toBeNull();
  });
});
