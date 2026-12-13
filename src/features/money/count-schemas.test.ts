import { describe, expect, it } from 'vitest';
import { closingCountInputSchema, closingCountReportSchema } from './count-schemas';

const baseRow = {
  id: '00000000-0000-4000-8000-000000000001',
  created_at: '2026-12-12T15:00:00+00:00',
  counted_by_role: 'attendant',
  counted_cash_minor: 1300000,
  expected_cash_minor: 1300000,
  cash_difference_minor: 0,
  float_known: false,
  note: null,
  cash_after_minor: 0,
  items: [],
};

const withMpesa = {
  ...baseRow,
  counted_mpesa_minor: 2700000,
  expected_mpesa_minor: 2800000,
  mpesa_difference_minor: -100000,
  mpesa_after_minor: 0,
};

describe('closingCountReportSchema', () => {
  it('accepts a count saved before M-Pesa existed', () => {
    const old = {
      ...baseRow,
      counted_mpesa_minor: null,
      expected_mpesa_minor: null,
      mpesa_difference_minor: null,
      mpesa_after_minor: null,
    };
    expect(closingCountReportSchema.safeParse([old]).success).toBe(true);
  });

  it('accepts a count with M-Pesa and a negative difference', () => {
    expect(closingCountReportSchema.safeParse([withMpesa]).success).toBe(true);
  });

  it('refuses a negative counted M-Pesa amount', () => {
    expect(
      closingCountReportSchema.safeParse([{ ...withMpesa, counted_mpesa_minor: -1 }]).success,
    ).toBe(false);
  });

  it('refuses an answer from the old report that lacks the M-Pesa keys', () => {
    expect(closingCountReportSchema.safeParse([baseRow]).success).toBe(false);
  });
});

describe('closingCountInputSchema', () => {
  const input = {
    shopId: '00000000-0000-4000-8000-000000000002',
    slug: 'mama-njeri',
    counted: '15000',
    mpesa: '8000',
    note: '',
  };

  it('accepts a typed M-Pesa total', () => {
    expect(closingCountInputSchema.safeParse(input).success).toBe(true);
  });

  it('refuses a missing or very long M-Pesa total', () => {
    expect(closingCountInputSchema.safeParse({ ...input, mpesa: undefined }).success).toBe(false);
    expect(closingCountInputSchema.safeParse({ ...input, mpesa: '1'.repeat(21) }).success).toBe(
      false,
    );
  });
});
