import { describe, expect, it } from 'vitest';
import { addExpenseInputSchema, expenseRowSchema, summarySchema, voidInputSchema } from './schemas';

const summary = {
  date: '2026-11-24',
  sales: { orders_count: 5, mpesa_minor: 75000, cash_minor: 270000, total_minor: 345000 },
  expenses: {
    total_minor: 55000,
    cash_minor: 35000,
    mpesa_minor: 20000,
    by_category: [{ category: 'transport', total_minor: 5000 }],
  },
  net_minor: 290000,
  includes_staff_pay: true,
};

describe('summarySchema', () => {
  it('accepts a good answer and a loss', () => {
    expect(summarySchema.safeParse(summary).success).toBe(true);
    expect(summarySchema.safeParse({ ...summary, net_minor: -100000 }).success).toBe(true);
  });
  it('rejects an unknown expense category and a missing field', () => {
    const bad = structuredClone(summary);
    (bad.expenses.by_category[0] as Record<string, unknown>).category = 'bribes';
    expect(summarySchema.safeParse(bad).success).toBe(false);
    const { includes_staff_pay: _removed, ...partial } = summary;
    expect(summarySchema.safeParse(partial).success).toBe(false);
  });
});

describe('expenseRowSchema', () => {
  it('accepts a row and rejects a zero amount', () => {
    const row = {
      id: 'e1',
      category: 'rent',
      amount_minor: 100000,
      spent_on: '2026-11-23',
      paid_from: 'mpesa',
      note: null,
      created_at: '2026-11-24T08:00:00Z',
      voided_at: null,
      void_reason: null,
    };
    expect(expenseRowSchema.safeParse(row).success).toBe(true);
    expect(expenseRowSchema.safeParse({ ...row, amount_minor: 0 }).success).toBe(false);
  });
});

describe('addExpenseInputSchema', () => {
  const good = {
    shopId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
    slug: 'mama-njeri',
    category: 'transport',
    amount: '500',
    date: '2026-11-24',
    source: 'cash',
    note: 'Matatu',
  };
  it('accepts a good input', () => {
    expect(addExpenseInputSchema.safeParse(good).success).toBe(true);
  });
  it('rejects a bad category, source, date and shop link', () => {
    for (const bad of [
      { ...good, category: 'bribes' },
      { ...good, source: 'bitcoin' },
      { ...good, date: '24/11/2026' },
      { ...good, slug: "a' or '1'='1" },
      { ...good, shopId: 'not-an-id' },
    ]) {
      expect(addExpenseInputSchema.safeParse(bad).success).toBe(false);
    }
  });
});

describe('voidInputSchema', () => {
  it('accepts a good input and rejects a bad id', () => {
    const good = {
      expenseId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
      slug: 'mama-njeri',
      date: '2026-11-24',
      reason: 'Entered by mistake',
    };
    expect(voidInputSchema.safeParse(good).success).toBe(true);
    expect(voidInputSchema.safeParse({ ...good, expenseId: 'x' }).success).toBe(false);
  });
});
