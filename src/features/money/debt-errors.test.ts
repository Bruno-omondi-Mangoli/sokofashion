import { describe, expect, it } from 'vitest';
import {
  creditLimitProblem,
  debtAdminProblem,
  debtProblem,
  debtProblemMessage,
} from './debt-errors';

describe('debtProblem', () => {
  it('maps the database codes', () => {
    expect(debtProblem('42501')).toBe('denied');
    expect(debtProblem('22023')).toBe('debtinvalid');
    expect(debtProblem('SF001')).toBe('stock');
    expect(debtProblem('SF019')).toBe('closed');
    expect(debtProblem('SF023')).toBe('creditlimit');
    expect(debtProblem('SF024')).toBe('overpay');
    expect(debtProblem('SF025')).toBe('notopen');
    expect(debtProblem('XX000')).toBe('failed');
    expect(debtProblem(undefined)).toBe('failed');
  });
});

describe('debtAdminProblem', () => {
  it('maps the owner action codes', () => {
    expect(debtAdminProblem('22023')).toBe('reason');
    expect(debtAdminProblem('SF017')).toBe('done');
    expect(debtAdminProblem('SF026')).toBe('haspayments');
    expect(debtAdminProblem('SF019')).toBe('closed');
  });
});

describe('creditLimitProblem', () => {
  it('maps the limit codes', () => {
    expect(creditLimitProblem('22023')).toBe('limitinvalid');
    expect(creditLimitProblem('42501')).toBe('denied');
  });
});

describe('debtProblemMessage', () => {
  it('has a message for every key the mappers can return', () => {
    const keys = [
      debtProblem('42501'),
      debtProblem('22023'),
      debtProblem('SF001'),
      debtProblem('SF002'),
      debtProblem('SF019'),
      debtProblem('SF022'),
      debtProblem('SF023'),
      debtProblem('SF024'),
      debtProblem('SF025'),
      debtProblem('other'),
      debtAdminProblem('22023'),
      debtAdminProblem('SF017'),
      debtAdminProblem('SF026'),
      creditLimitProblem('22023'),
      'amountformat',
      'noitems',
      'saleinvalid',
    ];
    for (const key of keys) {
      expect(debtProblemMessage(key)).not.toBeNull();
    }
  });

  it('gives nothing for an unknown or missing key', () => {
    expect(debtProblemMessage('nope')).toBeNull();
    expect(debtProblemMessage(undefined)).toBeNull();
  });
});
