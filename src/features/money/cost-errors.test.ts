import { describe, expect, it } from 'vitest';
import { costProblem, costProblemMessage } from './cost-errors';

describe('costProblem', () => {
  it('maps the database codes', () => {
    expect(costProblem('42501')).toBe('denied');
    expect(costProblem('22023')).toBe('costinvalid');
    expect(costProblem('SF002')).toBe('unavailable');
    expect(costProblem('XX000')).toBe('failed');
    expect(costProblem(undefined)).toBe('failed');
  });
});

describe('costProblemMessage', () => {
  it('has a message for every key', () => {
    for (const key of ['denied', 'costinvalid', 'unavailable', 'amountformat', 'failed']) {
      expect(costProblemMessage(key)).not.toBeNull();
    }
  });

  it('gives nothing for an unknown or missing key', () => {
    expect(costProblemMessage('nope')).toBeNull();
    expect(costProblemMessage(undefined)).toBeNull();
  });
});
